import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

IOS = Path(__file__).resolve().parents[1]


class ReadingTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which("swiftc"), "Requer compilador Swift")
    def test_cache(self):
        with tempfile.TemporaryDirectory() as folder:
            binary = Path(folder) / "reading-tests"
            subprocess.run(["swiftc", "-swift-version", "5", IOS / "Twitter/ReadingCache.swift",
                            IOS / "tests/ReadingTests.swift", "-o", binary], check=True)
            subprocess.run([binary], check=True, timeout=10)

    def test_all_page_scripts_parse(self):
        for file in (IOS / "Twitter").glob("*Script.swift"):
            with self.subTest(script=file.name):
                source = file.read_text(encoding="utf-8").split('#"""')[1].split('"""#')[0]
                subprocess.run(["node", "--check"], input=source.encode("utf-8"), check=True)
