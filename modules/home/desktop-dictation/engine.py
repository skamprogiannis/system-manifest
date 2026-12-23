"""Bounded microphone recording and local Whisper transcription. Nothing records during initialization."""
import array
import os
from pathlib import Path
import signal
import subprocess
import tempfile
import threading
import time
import wave

MAXIMUM_SECONDS = 30
# Speech gate: at least 0.3 s of 100 ms frames above roughly -50 dBFS RMS, so a
# short phrase inside a longer, mostly silent hold is still transcribed.
FRAME_SAMPLES = 1600
FRAME_MEAN_SQUARE = 10000
SPEECH_FRAMES = 3


def contains_speech(samples):
    loud = 0
    for offset in range(0, len(samples), FRAME_SAMPLES):
        frame = samples[offset:offset + FRAME_SAMPLES]
        if sum(x * x for x in frame) / len(frame) >= FRAME_MEAN_SQUARE:
            loud += 1
            if loud >= SPEECH_FRAMES:
                return True
    return False


class DictationEngine:
    def __init__(self, runtime_dir):
        self.runtime_dir = Path(runtime_dir)
        self.record_process = None
        self.record_dir = None
        self.record_lock = threading.RLock()
        self.timer = None

    def start(self):
        with self.record_lock:
            self.cancel()
            self.record_dir = tempfile.TemporaryDirectory(prefix='record-', dir=self.runtime_dir)
            path = str(Path(self.record_dir.name) / 'speech.wav')
            self.record_process = subprocess.Popen([os.environ['PW_RECORD_BIN'], '--rate=16000', '--channels=1', '--format=s16', path], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            time.sleep(0.12)
            if self.record_process.poll() is not None:
                self.cancel()
                raise RuntimeError('Microphone could not start')
            self.timer = threading.Timer(MAXIMUM_SECONDS, self._finish_recording)
            self.timer.daemon = True
            self.timer.start()

    def _finish_recording(self):
        with self.record_lock:
            if self.record_process is not None and self.record_process.poll() is None:
                self.record_process.send_signal(signal.SIGINT)
                try:
                    self.record_process.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    self.record_process.kill()
                    self.record_process.wait()

    def cancel(self):
        with self.record_lock:
            if self.timer:
                self.timer.cancel()
                self.timer = None
            self._finish_recording()
            self.record_process = None
            if self.record_dir:
                self.record_dir.cleanup()
                self.record_dir = None

    def stop(self):
        with self.record_lock:
            if self.record_dir is None:
                return ''
            self._finish_recording()
            if self.timer:
                self.timer.cancel()
            # Transfer ownership so a later cancel cannot delete the input mid-read.
            recording, self.record_dir = self.record_dir, None
            self.record_process = None
        try:
            path = Path(recording.name) / 'speech.wav'
            with wave.open(str(path), 'rb') as wav:
                raw = wav.readframes(wav.getnframes())
                duration = wav.getnframes() / wav.getframerate()
            samples = array.array('h', raw)
            if duration < 0.25 or not contains_speech(samples):
                return ''
            output = Path(recording.name) / 'transcript'
            subprocess.run([os.environ['WHISPER_BIN'], '-m', os.environ['WHISPER_MODEL'], '-f', str(path), '-l', 'en', '-t', os.environ['WHISPER_THREADS'], '-sns', '-nt', '-otxt', '-of', str(output)], check=True, timeout=35, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            text = output.with_suffix('.txt').read_text().strip()
            if text.lower() in ('[blank_audio]', '[silence]', '(silence)', '[music]'):
                return ''
            return text
        finally:
            recording.cleanup()
