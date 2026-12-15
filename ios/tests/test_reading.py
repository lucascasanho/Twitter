import json
import os
import plistlib
import time
import platform
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

IOS = Path(__file__).resolve().parents[1]


MODULES = ["TimelineRuntime", "IndicatorScript", "HomeReader", "HeaderScript", "TimelineScript", "PlaybackScript",
           "MediaPageScript", "ClassicPageScript", "BatchScript", "ReadingScript", "NavigationScript"]


def simulator(*args, timeout=180):
    print("simctl", args[0], flush=True)
    return subprocess.check_output(["xcrun", "simctl", *args], text=True, timeout=timeout).strip()


class ReadingTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which("swiftc"), "Requer compilador Swift")
    def test_cache(self):
        with tempfile.TemporaryDirectory() as folder:
            binary = Path(folder) / "reading-tests"
            subprocess.run(["swiftc", "-swift-version", "5", IOS / "Twitter/ReadingCache.swift",
                            IOS / "tests/ReadingTests.swift", "-o", binary], check=True)
            subprocess.run([binary], check=True, timeout=10)

    @unittest.skipUnless(platform.system() == "Darwin", "Requer AppKit e WKWebView do macOS")
    def test_automatic_webkit(self):
        with tempfile.TemporaryDirectory() as folder:
            binary = Path(folder) / "webkit-tests"
            subprocess.run(["xcrun", "swiftc", "-swift-version", "5", "-D", "DEBUG", "-target",
                            platform.machine() + "-apple-macosx14.0",
                            *[IOS / "Twitter" / (name + ".swift") for name in MODULES],
                            IOS / "tests/TimelineWebKitTests.swift", "-o", binary], check=True)
            subprocess.run([binary], check=True, timeout=80)

    @unittest.skipUnless(platform.system() == "Darwin" and
                         (os.getenv("GITHUB_ACTIONS") or os.getenv("TEST_IPHONE_SIMULATOR")),
                         "Requer simulador iOS no Actions ou TEST_IPHONE_SIMULATOR=1")
    def test_simulator_webkit(self):
        # Never install on a developer's simulator. Create a disposable one with an installed runtime.
        devices = json.loads(simulator("list", "devices", "available", "-j"))["devices"]
        candidates = [(rt, d["deviceTypeIdentifier"]) for rt, group in devices.items()
                      if ".iOS-" in rt and int(rt.split(".iOS-")[1].split("-")[0]) >= 17
                      for d in group if ".iPhone-" in d.get("deviceTypeIdentifier", "")]
        if not candidates:
            self.skipTest("Nenhum runtime iOS com iPhone disponível")
        # Pin the SDK's matching runtime where possible. A newer installed runtime can
        # target a different Xcode than DEVELOPER_DIR. Prefer a compact iPhone for CI.
        version = subprocess.check_output(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-version"],
                                          text=True).strip()
        sdk_version = tuple(map(int, version.split(".")[:2]))

        def priority(pair):
            rt, model = pair
            system = tuple(map(int, rt.split(".iOS-")[1].split("-")[:2]))
            return system <= sdk_version, system, "iPhone-16e" in model, "iPhone-16" in model

        runtime, kind = max(candidates, key=priority)
        print("Simulator SDK", version, flush=True)
        print("Testing iPhone simulator", runtime, kind, flush=True)
        identifier = "social.espelunca.fixture.reading"
        with tempfile.TemporaryDirectory() as folder:
            app = Path(folder) / "Fixture.app"
            app.mkdir()
            (app / "Info.plist").write_bytes(plistlib.dumps(dict(
                CFBundleExecutable="Fixture", CFBundleIdentifier=identifier, CFBundleName="Fixture",
                CFBundlePackageType="APPL", CFBundleVersion="1", CFBundleShortVersionString="1.0",
                MinimumOSVersion="17.0", UIDeviceFamily=[1], UILaunchScreen={})))
            files = MODULES + ["ReadingStore", "ReadingCache"]
            sdk = subprocess.check_output(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-path"], text=True).strip()
            subprocess.run(["xcrun", "--sdk", "iphonesimulator", "swiftc", "-sdk", sdk, "-swift-version", "5",
                            "-D", "DEBUG", "-D", "TIMELINE_FIXTURE", "-target",
                            platform.machine() + "-apple-ios17.0-simulator",
                            *[IOS / "Twitter" / (name + ".swift") for name in files],
                            IOS / "tests/TimelineWebKitTests.swift", "-o", app / "Fixture"], check=True)
            route_app = self.build_route_app(Path(folder), sdk)
            udid = simulator("create", "ReadingFixture", kind, runtime)
            try:
                print(simulator("bootstatus", udid, "-b", timeout=360)[-400:], flush=True)
                simulator("install", udid, str(app), timeout=300)
                simulator("launch", udid, identifier)
                log = Path(simulator("get_app_container", udid, identifier, "data")) / "Documents/fixture.log"
                for _ in range(120):
                    output = log.read_text() if log.exists() else ""
                    if "PASS" in output or "ERROR" in output or "No automatic" in output:
                        break
                    time.sleep(1)
                print("iOS WKWebView", output, flush=True)
                self.assertIn("PASS", output)
                self.verify_widget_route(udid, route_app)
            finally:
                simulator("delete", udid)

    @staticmethod
    def build_route_app(folder, sdk):
        app = folder / "Twitter.app"
        app.mkdir()
        # Same SwiftUI @main, app sources, scheme, exported draft type and BG registration.
        info = dict(CFBundleExecutable="Twitter", CFBundleName="Twitter", CFBundleIdentifier="social.espelunca.twitter",
                    CFBundlePackageType="APPL", CFBundleVersion="14", CFBundleShortVersionString="0.9.0",
                    MinimumOSVersion="16.0", UIDeviceFamily=[1], UILaunchScreen={},
                    UIBackgroundModes=["fetch"], BGTaskSchedulerPermittedIdentifiers=["social.espelunca.twitter.unread"],
                    CFBundleURLTypes=[dict(CFBundleURLSchemes=["espeluncatwitter"])],
                    UTExportedTypeDeclarations=[dict(UTTypeIdentifier="social.espelunca.twitter.draft",
                                                     UTTypeConformsTo=["public.data"])])
        (app / "Info.plist").write_bytes(plistlib.dumps(info))
        subprocess.run(["xcrun", "--sdk", "iphonesimulator", "swiftc", "-sdk", sdk, "-swift-version", "5",
                        "-D", "ROUTING_TESTS", "-target", platform.machine() + "-apple-ios16.0-simulator",
                        *sorted((IOS / "Twitter").glob("*.swift")), *sorted((IOS / "Shared").glob("*.swift")),
                        IOS / "tests/RoutingProbe.swift", "-o", app / "Twitter"], check=True)
        return app

    def verify_widget_route(self, udid, app):
        simulator("install", udid, str(app), timeout=300)
        folder = Path(simulator("get_app_container", udid, "social.espelunca.twitter", "data"))
        log = folder / "Documents/route.log"
        for step in (1, 2, 3):
            if step == 3:
                simulator("launch", udid, "com.apple.Preferences")
                time.sleep(2)
            simulator("openurl", udid, "espeluncatwitter://compose/widget/write")
            expected = ["requests=" + str(step), "active=true", "widget=true", "editors=1", "home=false",
                        "focused=true", "visible=true", "same=true", "kept=true"]
            for _ in range(60):
                state = log.read_text() if log.exists() else "No app window"
                if all(e in state for e in expected):
                    break
                time.sleep(1)
            print("Widget URL", step, state, flush=True)
            self.assertTrue(all(e in state for e in expected), state)

    def test_all_page_scripts_parse(self):
        for file in (IOS / "Twitter").glob("*Script.swift"):
            with self.subTest(script=file.name):
                source = file.read_text(encoding="utf-8").split('#"""')[1].split('"""#')[0]
                subprocess.run(["node", "--check"], input=source.encode("utf-8"), check=True)
