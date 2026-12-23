"""Focused tests for the desktop dictation command wrapper."""
import importlib.util
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest

SOURCE = Path(__file__).with_name('client.py')
SPEC = importlib.util.spec_from_file_location('desktop_dictation_client', SOURCE)
client = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(client)


class ClientTests(unittest.TestCase):
    def test_stop_copies_text_without_conflicting_stdin(self):
        with TemporaryDirectory() as directory:
            runtime = Path(directory)
            calls = []
            original_runtime, original_request = client.runtime_dir, client.request
            original_run, original_notify, original_stop = client.subprocess.run, client.notify, client.stop_service
            try:
                client.runtime_dir = lambda: runtime
                client.state_path().write_text('recording\n')
                client.request = lambda *_args, **_kwargs: {'text': 'private local text'}
                client.subprocess.run = lambda args, **kwargs: calls.append((args, kwargs)) or SimpleNamespace(returncode=0)
                client.notify = lambda *_args, **_kwargs: None
                client.stop_service = lambda: None
                self.assertEqual(client.stop(), 0)
            finally:
                client.runtime_dir, client.request = original_runtime, original_request
                client.subprocess.run, client.notify, client.stop_service = original_run, original_notify, original_stop
        self.assertFalse((runtime / 'recording').exists())
        self.assertEqual(calls[0][0], ['wl-copy'])
        self.assertEqual(calls[0][1]['input'], b'private local text')
        self.assertNotIn('stdin', calls[0][1])

    def test_press_during_unfinished_recording_finishes_it(self):
        with TemporaryDirectory() as directory:
            runtime = Path(directory)
            stopped = []
            original_runtime, original_stop = client.runtime_dir, client.stop
            original_systemctl = client.run_systemctl
            try:
                client.runtime_dir = lambda: runtime
                client.state_path().write_text('7\n')
                client.stop = lambda: stopped.append(True) or 0
                client.run_systemctl = lambda *_args: self.fail('service must not be restarted')
                self.assertEqual(client.start(), 0)
            finally:
                client.runtime_dir, client.stop = original_runtime, original_stop
                client.run_systemctl = original_systemctl
        self.assertEqual(stopped, [True])

    def test_commands_hold_a_lock_outside_the_service_directory(self):
        with TemporaryDirectory() as directory:
            original_runtime = client.user_runtime_dir
            try:
                client.user_runtime_dir = lambda: Path(directory)
                with client.exclusive():
                    descriptor = client.os.open(Path(directory) / 'desktop-dictation.lock', client.os.O_RDWR)
                    try:
                        with self.assertRaises(BlockingIOError):
                            client.fcntl.flock(descriptor, client.fcntl.LOCK_EX | client.fcntl.LOCK_NB)
                    finally:
                        client.os.close(descriptor)
            finally:
                client.user_runtime_dir = original_runtime


if __name__ == '__main__':
    unittest.main()
