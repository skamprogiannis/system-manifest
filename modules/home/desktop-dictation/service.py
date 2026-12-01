"""Loopback dictation interface for the desktop-dictation client."""
import argparse
import hmac
import json
import os
from pathlib import Path
import secrets
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from engine import MAXIMUM_SECONDS


class DictationServer(ThreadingHTTPServer):
    daemon_threads = True

    def __init__(self, address, engine, token):
        self.engine = engine
        self.token = token
        self.recording = False
        self.generation = 0
        self.state_lock = threading.Lock()
        self.job_lock = threading.Lock()
        super().__init__(address, DictationHandler)


class DictationHandler(BaseHTTPRequestHandler):
    def setup(self):
        super().setup()
        self.connection.settimeout(10)

    def log_message(self, *_):
        pass  # Do not log microphone text or authorization headers.

    def reply(self, status, value):
        data = json.dumps(value).encode()
        self.send_response(status)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(data)))
        self.send_header('Cache-Control', 'no-store')
        self.end_headers()
        try:
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def do_POST(self):
        if self.headers.get('Origin'):
            return self.reply(403, {'error': 'Browser requests are not accepted'})
        if not hmac.compare_digest(self.headers.get('Authorization', ''), 'Bearer ' + self.server.token):
            return self.reply(401, {'error': 'Dictation session authorization required'})
        try:
            length = int(self.headers.get('Content-Length', '0'))
            if not 0 < length <= 20000:
                return self.reply(413, {'error': 'Invalid request size'})
            data = json.loads(self.rfile.read(length))
            if not isinstance(data, dict):
                raise ValueError('Expected object')
        except (ValueError, TimeoutError):
            return self.reply(400, {'error': 'Invalid JSON request'})
        server = self.server
        try:
            if self.path == '/v1/dictation/cancel':
                with server.state_lock:
                    server.generation += 1
                    server.recording = False
                    server.engine.cancel()
                return self.reply(200, {'cancelled': True})
            if self.path == '/v1/dictation/start':
                with server.state_lock:
                    if server.recording or server.job_lock.locked():
                        return self.reply(409, {'error': 'Dictation is already busy'})
                    server.engine.start()
                    server.recording = True
                    server.generation += 1
                return self.reply(200, {'recording': True, 'maximum_seconds': MAXIMUM_SECONDS})
            if self.path == '/v1/dictation/stop':
                with server.state_lock:
                    if not server.recording or not server.job_lock.acquire(False):
                        return self.reply(409, {'error': 'No available recording'})
                    server.recording = False
                    generation = server.generation
                try:
                    text = server.engine.stop()
                    with server.state_lock:
                        if generation != server.generation:
                            text = ''
                    return self.reply(200, {'text': text})
                finally:
                    server.job_lock.release()
            return self.reply(404, {'error': 'Unknown operation'})
        except Exception as error:
            print(json.dumps({'operation': self.path, 'error_type': type(error).__name__}), flush=True)
            return self.reply(503, {'error': 'Local dictation failed'})

    def do_GET(self):
        if self.path == '/health':
            return self.reply(200, {'service': 'desktop-dictation', 'version': 1, 'recording': self.server.recording})
        return self.reply(404, {'error': 'Unknown operation'})


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--port', type=int, default=11437)
    parser.add_argument('--runtime-dir', type=Path, required=True)
    args = parser.parse_args()
    os.umask(0o077)
    args.runtime_dir.mkdir(parents=True, exist_ok=True, mode=0o700)
    from engine import DictationEngine
    token = secrets.token_hex(32)
    engine = DictationEngine(args.runtime_dir)
    server = DictationServer(('127.0.0.1', args.port), engine, token)
    (args.runtime_dir / 'token').write_text(token)
    try:
        server.serve_forever()
    finally:
        engine.cancel()
        server.server_close()


if __name__ == '__main__':
    main()
