import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

IOS = Path(__file__).resolve().parents[1]


class DraftTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which('swiftc'), 'Requer compilador Swift')
    def test_unicode_review(self):
        with tempfile.TemporaryDirectory() as folder:
            binary = Path(folder) / 'review-tests'
            subprocess.run(['swiftc', '-swift-version', '5', IOS / 'Twitter/ReviewDiff.swift',
                            IOS / 'tests/ReviewDiffTests.swift', '-o', binary], check=True)
            subprocess.run([binary], check=True, timeout=10)

    @unittest.skipUnless(shutil.which('swiftc'), 'Requer compilador Swift')
    def test_portuguese_drafts(self):
        with tempfile.TemporaryDirectory() as folder:
            binary = Path(folder) / 'draft-tests'
            subprocess.run(['swiftc', '-swift-version', '5', IOS / 'Twitter/DraftProofreader.swift',
                            IOS / 'tests/DraftTests.swift', '-o', binary], check=True)
            subprocess.run([binary], check=True, timeout=10)
