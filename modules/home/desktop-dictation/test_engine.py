"""Tests for the recording speech gate."""
import array
import unittest

from engine import FRAME_SAMPLES, contains_speech


def frames(*levels):
    return array.array('h', [value for level in levels for value in [level, -level] * (FRAME_SAMPLES // 2)])


class SpeechGateTests(unittest.TestCase):
    def test_short_phrase_in_long_silent_hold_counts_as_speech(self):
        self.assertTrue(contains_speech(frames(*[5] * 80, 400, 400, 400, *[5] * 20)))

    def test_silence_and_single_clicks_are_rejected(self):
        self.assertFalse(contains_speech(frames(*[5] * 100)))
        self.assertFalse(contains_speech(frames(*[5] * 50, 3000, *[5] * 50, 3000)))


if __name__ == '__main__':
    unittest.main()
