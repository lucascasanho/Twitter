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
                self.verify_widget_route(udid, Path(folder))
            finally:
                simulator("delete", udid)

    def verify_widget_route(self, udid, folder):
        # Build the real app with resources and extensions in a disposable copy.
        # XCUIApplication.open handles the cold launch. Later URL deliveries use
        # XCUIDevice.system so they do not terminate the running app.
        if os.getenv("GITHUB_ACTIONS"):
            # Connect a visible Simulator window to this run's disposable device
            # for delivery of real XCTest gestures, even on a headless CI host.
            simulator_app = Path(os.environ["DEVELOPER_DIR"]) / "Applications/Simulator.app"
            display = subprocess.run(["open", "-a", simulator_app, "--args", "-CurrentDeviceUDID", udid],
                                     timeout=60)
            print("Simulator display launch", display.returncode, flush=True)
        root = folder / "route"
        root.mkdir()
        for name in ("Twitter", "Widget", "Shared", "Share"):
            shutil.copytree(IOS / name, root / name)
        shutil.copyfile(IOS / "tests/RoutingProbe.swift", root / "Twitter/RoutingProbe.swift")
        shutil.copyfile(IOS / "tests/WidgetRouteUITests.swift", root / "WidgetRouteUITests.swift")
        spec = (IOS / "project.yml").read_text()
        spec = spec.replace("        PRODUCT_NAME: Twitter\n",
                            '        PRODUCT_NAME: Twitter\n        SWIFT_ACTIVE_COMPILATION_CONDITIONS: "$(inherited) ROUTING_TESTS"\n')
        spec += """
  WidgetRouteUITests:
    type: bundle.ui-testing
    platform: iOS
    deploymentTarget: "17.0"
    sources: [WidgetRouteUITests.swift]
    dependencies:
      - target: Twitter
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: social.espelunca.twitter.uitests
        TEST_TARGET_NAME: Twitter
schemes:
  RouteTests:
    build:
      targets:
        Twitter: all
        WidgetRouteUITests: [test]
    test:
      config: Release
      targets: [WidgetRouteUITests]
"""
        (root / "project.yml").write_text(spec)
        if not shutil.which("xcodegen") and os.getenv("GITHUB_ACTIONS"):
            subprocess.run(["brew", "install", "xcodegen"], check=True, timeout=240)
        subprocess.run(["xcodegen", "generate"], cwd=root, check=True)
        result = subprocess.run(["xcodebuild", "-project", "Twitter.xcodeproj",
                                 "-scheme", "RouteTests", "-configuration", "Release",
                                 "-destination", "platform=iOS Simulator,id=" + udid,
                                 "-derivedDataPath", folder / "RouteBuild", "-parallel-testing-enabled", "NO",
                                 "test"], cwd=root, timeout=840, text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        for line in result.stdout.splitlines():
            if any(token in line for token in ("Widget URL ", "Widget UI ", "error:", "Test Case ",
                                                "Synthesize event", "Waiting for idle", "Tap ", "Press ",
                                                " failed", "TEST FAILED", "TEST SUCCEEDED", "XCTAssert")):
                print(line[:600], flush=True)
        if result.returncode:
            print(result.stdout[-2200:], flush=True)
        trace = ""
        try:
            data = Path(simulator("get_app_container", udid, "social.espelunca.twitter", "data"))
            trace = (data / "Documents/route.log").read_text()
            print("Widget URL trace", trace, flush=True)
        except (OSError, subprocess.SubprocessError):
            print("No widget trace", flush=True)
        if result.returncode or not trace:
            self.diagnose_route(udid)
        result.check_returncode()
        pid = None
        for step in (1, 2, 3):
            expected = ["requests=" + str(step), "active=true", "widget=true", "editors=1", "home=false",
                        "focused=true", "visible=true", "same=true", "kept=true", "covered=false"]
            match = next((line for line in trace.splitlines() if all(e in line.split() for e in expected)), None)
            self.assertTrue(match, "Missing successful widget step " + str(step))
            if pid is None:
                pid = match.split()[0]
            self.assertEqual(pid, match.split()[0], "App restarted during widget flow")

    @staticmethod
    def diagnose_route(udid):
        # Only a fresh, unauthenticated simulator. Never read another device's logs.
        reports = Path.home() / "Library/Logs/DiagnosticReports"
        for report in sorted(reports.glob("Twitter-*.ips"))[-3:]:
            try:
                data = json.loads(report.read_text().split("\n", 1)[1])
                if data.get("bundleInfo", {}).get("CFBundleIdentifier") != "social.espelunca.twitter":
                    continue
                print("Simulator crash", data.get("exception"), data.get("termination"), data.get("asi"))
                for thread in data.get("threads", []):
                    if thread.get("triggered"):
                        print([frame.get("symbol", frame.get("imageOffset")) for frame in thread["frames"][:24]])
            except (OSError, ValueError, IndexError):
                continue
        predicate = ('(process == "Twitter" AND (messageType == error OR messageType == fault OR '
                     'eventMessage CONTAINS[c] "exception" OR eventMessage CONTAINS[c] "fatal")) OR '
                     '((process == "SpringBoard" OR process == "runningboardd") AND '
                     'eventMessage CONTAINS[c] "espeluncatwitter")')
        try:
            output = simulator("spawn", udid, "log", "show", "--last", "4m", "--style", "compact",
                               "--predicate", predicate, timeout=60)
            print("Simulator errors", output[-5000:], flush=True)
        except subprocess.SubprocessError:
            print("No simulator console")

    def test_all_page_scripts_parse(self):
        for file in (IOS / "Twitter").glob("*Script.swift"):
            with self.subTest(script=file.name):
                source = file.read_text(encoding="utf-8").split('#"""')[1].split('"""#')[0]
                subprocess.run(["node", "--check"], input=source.encode("utf-8"), check=True)
