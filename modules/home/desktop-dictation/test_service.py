import http.client
import json
import threading
import unittest

from service import DictationServer


class FakeEngine:
    def __init__(self):
        self.recording = False

    def start(self):
        self.recording = True

    def stop(self):
        self.recording = False
        return 'What paid service do you need?'

    def cancel(self):
        self.recording = False



class DictationInterfaceTests(unittest.TestCase):
    def setUp(self):
        self.engine = FakeEngine()
        self.server = DictationServer(('127.0.0.1', 0), self.engine, 'test-token')
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()

    def request(self, method, path, value=None, token='test-token', origin=None):
        conn = http.client.HTTPConnection(*self.server.server_address, timeout=3)
        headers = {'Authorization': 'Bearer ' + token, 'Content-Type': 'application/json'}
        if origin:
            headers['Origin'] = origin
        conn.request(method, path, None if value is None else json.dumps(value), headers)
        response = conn.getresponse()
        data = response.read()
        status = response.status
        conn.close()
        return status, data

    def test_microphone_requires_session_token_and_rejects_browser_origin(self):
        self.assertEqual(self.request('POST', '/v1/dictation/start', {}, token='bad')[0], 401)
        self.assertEqual(self.request('POST', '/v1/dictation/start', {}, origin='https://example.com')[0], 403)
        self.assertFalse(self.engine.recording)

    def test_dictation_returns_draft_without_sending_a_conversation(self):
        self.assertEqual(self.request('POST', '/v1/dictation/start', {})[0], 200)
        self.assertTrue(self.engine.recording)
        status, data = self.request('POST', '/v1/dictation/stop', {})
        self.assertEqual(status, 200)
        self.assertEqual(json.loads(data)['text'], 'What paid service do you need?')
        self.assertFalse(self.engine.recording)

    def test_second_start_does_not_create_another_recording_and_cancel_is_idempotent(self):
        self.request('POST', '/v1/dictation/start', {})
        self.assertEqual(self.request('POST', '/v1/dictation/start', {})[0], 409)
        for _ in range(2):
            self.assertEqual(self.request('POST', '/v1/dictation/cancel', {})[0], 200)
        self.assertFalse(self.engine.recording)
        self.assertEqual(self.request('POST', '/v1/dictation/stop', {})[0], 409)

    def test_health_reports_service_without_authorization(self):
        status, data = self.request('GET', '/health', token='bad')
        self.assertEqual(status, 200)
        self.assertEqual(json.loads(data), {'service': 'desktop-dictation', 'version': 1, 'recording': False})

    def test_speech_synthesis_routes_are_not_served(self):
        self.assertEqual(self.request('POST', '/v1/speech', {'text': 'Welcome.'})[0], 404)
        self.assertEqual(self.request('GET', '/v1/voices')[0], 404)

    def test_failed_recording_is_recoverable_and_does_not_expose_internal_paths(self):
        def fail():
            raise RuntimeError('/private/path microphone unavailable')
        self.engine.start = fail
        status, data = self.request('POST', '/v1/dictation/start', {})
        self.assertEqual(status, 503)
        self.assertNotIn(b'/private/path', data)
        self.assertEqual(self.request('POST', '/v1/dictation/cancel', {})[0], 200)



if __name__ == '__main__':
    unittest.main()
