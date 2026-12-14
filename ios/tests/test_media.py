import platform
import subprocess
import tempfile
import unittest
from pathlib import Path

IOS = Path(__file__).resolve().parents[1]


class MediaTests(unittest.TestCase):
    @unittest.skipUnless(platform.system() == 'Darwin', 'Requer AVFoundation e ImageIO do macOS')
    def test_apple_media(self):
        with tempfile.TemporaryDirectory() as folder:
            binary = Path(folder) / 'media-tests'
            subprocess.run(['xcrun', 'swiftc', '-swift-version', '5',
                            IOS / 'Twitter/MediaTransfer.swift', IOS / 'Twitter/HLS.swift',
                            IOS / 'tests/MediaTests.swift', '-o', binary], check=True)
            subprocess.run([binary, IOS / 'tests/clip.mp4'], check=True, timeout=60)
