"""Private, on-demand desktop dictation backed by the local Whisper service."""
from contextlib import contextmanager
import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys
import time
import urllib.error
import urllib.request

PORT = 11437
UNIT = 'desktop-dictation.service'


def user_runtime_dir():
    value = os.environ.get('XDG_RUNTIME_DIR')
    if not value:
        raise RuntimeError('No user runtime directory is available')
    return Path(value)


def runtime_dir():
    return user_runtime_dir() / 'desktop-dictation'


@contextmanager
def exclusive():
    """Serialize commands: the key-release stop must wait for a still-running start.

    The lock lives outside the service runtime directory, which systemd removes
    whenever the service stops.
    """
    path = user_runtime_dir() / 'desktop-dictation.lock'
    descriptor = os.open(path, os.O_RDWR | os.O_CREAT, 0o600)
    try:
        fcntl.flock(descriptor, fcntl.LOCK_EX)
        yield
    finally:
        os.close(descriptor)


def state_path():
    return runtime_dir() / 'recording'


def notify(summary, body='', replace=''):
    """Show a notification, replacing an earlier one when its id is given; return the new id."""
    command = ['notify-send', '-a', 'Dictation', '-p']
    if replace.isdigit():
        command += ['-r', replace]
    try:
        result = subprocess.run([*command, summary, body], check=False, capture_output=True,
                                stdin=subprocess.DEVNULL, timeout=5)
    except (OSError, subprocess.SubprocessError):
        return ''
    value = result.stdout.decode(errors='ignore').strip()
    return value if value.isdigit() else ''


def notification_id():
    try:
        value = state_path().read_text().strip()
    except OSError:
        return ''
    return value if value.isdigit() else ''


def run_systemctl(*args):
    return subprocess.run(['systemctl', '--user', *args], check=False,
                          stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def token():
    path = runtime_dir() / 'token'
    try:
        value = path.read_text().strip()
    except OSError:
        return ''
    return value if len(value) == 64 and all(character in '0123456789abcdef' for character in value) else ''


def request(path, payload, timeout=40):
    secret = token()
    if not secret:
        raise RuntimeError('Dictation service did not become ready')
    body = json.dumps(payload, separators=(',', ':')).encode()
    request = urllib.request.Request(
        f'http://127.0.0.1:{PORT}{path}', body,
        headers={'Authorization': 'Bearer ' + secret, 'Content-Type': 'application/json'},
        method='POST')
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        with opener.open(request, timeout=timeout) as response:
            return json.load(response)
    except (OSError, ValueError, urllib.error.HTTPError) as error:
        raise RuntimeError('Local dictation failed') from error


def wait_until_ready():
    deadline = time.monotonic() + 5
    while time.monotonic() < deadline:
        if token():
            return
        time.sleep(.05)
    raise RuntimeError('Dictation service did not become ready')


def stop_service():
    run_systemctl('stop', UNIT)


def start():
    if state_path().exists():
        # A recording is still open because its key release was missed (for
        # example, Super released before T); this press finishes it instead.
        return stop()
    if run_systemctl('start', UNIT).returncode != 0:
        notify('Dictation unavailable', 'The local service could not start.')
        return 1
    try:
        wait_until_ready()
        request('/v1/dictation/start', {}, timeout=8)
        shown = notify('Listening…', 'Release Super+T to transcribe (30 s maximum).')
        state_path().write_text(shown + '\n')
        state_path().chmod(0o600)
        return 0
    except (OSError, RuntimeError):
        stop_service()
        notify('Dictation unavailable', 'The microphone or local transcription service could not start.')
        return 1


def stop():
    state = state_path()
    if not state.exists():
        return 0
    shown = notify('Transcribing…', replace=notification_id())
    try:
        response = request('/v1/dictation/stop', {}, timeout=40)
        text = response.get('text', '') if isinstance(response, dict) else ''
        if not isinstance(text, str) or not text.strip():
            notify('No speech detected', replace=shown)
            return 0
        subprocess.run(['wl-copy'], input=text.encode(), check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        notify('Transcription copied', 'Paste it where you need it.', replace=shown)
        return 0
    except (OSError, RuntimeError, subprocess.SubprocessError):
        notify('Transcription failed', 'No text was copied.', replace=shown)
        return 1
    finally:
        try:
            state.unlink(missing_ok=True)
        finally:
            stop_service()


def cancel():
    state = state_path()
    if not state.exists():
        return 0
    try:
        request('/v1/dictation/cancel', {}, timeout=8)
    except RuntimeError:
        pass
    finally:
        shown = notification_id()
        state.unlink(missing_ok=True)
        stop_service()
    notify('Dictation cancelled', replace=shown)
    return 0


COMMANDS = {'start': start, 'stop': stop, 'cancel': cancel}


def main():
    command = COMMANDS.get(sys.argv[1]) if len(sys.argv) == 2 else None
    if command is None:
        print('Usage: desktop-dictation start|stop|cancel', file=sys.stderr)
        return 2
    with exclusive():
        return command()


if __name__ == '__main__':
    raise SystemExit(main())
