import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

IOS = Path(__file__).resolve().parents[1]


class UnreadTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which('swiftc'), 'Requer compilador Swift')
    def test_unread_state(self):
        with tempfile.TemporaryDirectory() as folder:
            binary = Path(folder) / 'unread-tests'
            subprocess.run(['swiftc', '-swift-version', '5', IOS / 'Twitter/UnreadState.swift',
                            IOS / 'tests/UnreadTests.swift', '-o', binary], check=True)
            subprocess.run([binary], check=True, timeout=10)
