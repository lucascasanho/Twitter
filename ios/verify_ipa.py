"""Check a CI artifact and extract unsigned packages. Does not sign or install."""
import argparse
import hashlib
import io
from pathlib import Path
import plistlib
import struct
import subprocess
import textwrap
import zipfile

APP = "Payload/Twitter.app/"
BUNDLE = "social.espelunca.twitter"
PLUGINS = {
    "TwitterWidget": ("widget", "com.apple.widgetkit-extension"),
    "TwitterShare": ("share", "com.apple.share-services"),
}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def revision():
    return subprocess.check_output(["git", "rev-parse", "HEAD"], text=True, cwd=Path(__file__).resolve().parent).strip()


def audit_sources(package, executable):
    # Match each complete JS program, including whitespace. Swift can pool or inline literals.
    root = Path(__file__).resolve().parent / "Twitter"
    require(b"TwitterBird" in package.read(APP + "Assets.car"), "Missing TwitterBird catalog entry")
    scripts = sorted(root.glob("*Script.swift"))
    require(len(scripts) >= 13 and any(f.stem == "IndicatorScript" for f in scripts), "Missing script sources")
    for file in scripts:
        literal = file.read_text(encoding="utf8").split('#"""')[1].split('"""#')[0]
        source = textwrap.dedent(literal).strip()
        require(source.encode("utf-8") in executable, "Mismatch in " + file.stem)
    for symbol in [b"HomeReader", b"ReadingStore", b"DrawerProfileReader", b"DraftHostingController",
                   b"window.__classicTimeline?.batch()", b"#1DA1F2",
                   b"QuickRoute", b"QuickComposer", b"QuickTweetEditor", b"KeyboardPage", b"ReviewModel",
                   b"PublishSession", b"OpenTweetControl"]:
        require(symbol in executable, "Missing " + symbol.decode())
    for stale in [b"RoutingProbe", b"FixtureApplication", b"window.classicDevelopment=true",
                  b"window.runSampler", b"pair.latest.click()", b"trigger.click()", "Seguindo · ordem".encode(),
                  b"container.replaceChildren(...sorted.map", b"width:30px;height:25px;background:transparent"]:
        require(stale not in executable, "Obsolete implementation in app")
    print(f"Verified {len(scripts)} embedded scripts, routing, keyboard, composer, reader and bird asset")


def audit_intents(package, base, widget):
    metadata = package.read(base + "Metadata.appintents/extract.actionsdata")
    names = ["OpenTweetControl"] if widget else [
        "OpenTweetControl", "NewTweetIntent", "PrepareTweetIntent", "ContinueTweetIntent"
    ]
    for name in names:
        require(name.encode() in metadata, "Missing App Intent " + name)
    print("App Intents", ", ".join(names))


def check(data, extensions):
    with zipfile.ZipFile(io.BytesIO(data)) as package:
        require(package.testzip() is None, "Invalid IPA CRC")
        paths = package.namelist()
        require(not any("/_CodeSignature/" in p or p.endswith((".mobileprovision", ".p12", ".p8")) for p in paths),
                "Unexpected signing material")
        bundles = [(APP, BUNDLE, None)]
        if extensions:
            for name, (suffix, point) in PLUGINS.items():
                bundles.append((APP + "PlugIns/" + name + ".appex/", BUNDLE + "." + suffix, point))
        require({p for p in paths if p.endswith(".appex/Info.plist")} ==
                {base + "Info.plist" for base, _, point in bundles if point}, "Unexpected embedded targets")
        for base, identifier, point in bundles:
            info = plistlib.loads(package.read(base + "Info.plist"))
            require(info["CFBundleIdentifier"] == identifier, identifier)
            require(info["CFBundleShortVersionString"] == "0.9.2" and info["CFBundleVersion"] == "16", "Version")
            require(info["UIDeviceFamily"] == [1], "iPhone only")
            require(info.get("TwitterSourceRevision") == revision(), "Wrong commit " + identifier)
            if point:
                require(info["NSExtension"]["NSExtensionPointIdentifier"] == point, point)
            else:
                require(bool(info.get("NSPhotoLibraryAddUsageDescription")), "Photos add permission")
                require("espeluncatwitter" in info["CFBundleURLTypes"][0]["CFBundleURLSchemes"], "URL scheme")
                require(info["UIApplicationSceneManifest"]["UIApplicationSupportsMultipleScenes"] is False,
                        "Single scene manifest")
                audit_intents(package, base, False)
            blob = package.read(base + info["CFBundleExecutable"])
            if not point:
                audit_sources(package, blob)
            elif point == "com.apple.widgetkit-extension":
                audit_intents(package, base, True)
                for value in [b"espeluncatwitter://compose/widget/", b"social.espelunca.twitter.new",
                              b"social.espelunca.twitter.control"]:
                    require(value in blob, "Missing widget destination or kind")
            magic, cpu, _, kind, count = struct.unpack_from("<IIIII", blob)
            require((magic, cpu, kind) == (0xfeedfacf, 0x100000c, 2), "Not an ARM64 executable")
            offset = 32
            frameworks = set()
            for _ in range(count):
                cmd, length = struct.unpack_from("<II", blob, offset)
                require(cmd != 0x1d and length >= 8 and offset + length <= len(blob),
                        "Unexpected signature or load command")
                if (cmd & 0x7FFFFFFF) in (0xC, 0x18, 0x1F, 0x23):
                    start = struct.unpack_from("<I", blob, offset + 8)[0]
                    require(12 <= start < length, "Invalid load path")
                    path = blob[offset + start:offset + length].split(b"\0", 1)[0].decode()
                    frameworks.add(path.rsplit("/", 1)[-1])
                offset += length
            if not point:
                require("WebKit" in frameworks, "Missing WebKit")
            elif point == "com.apple.widgetkit-extension":
                require("WidgetKit" in frameworks, "Missing WidgetKit")
            print("Direct links", sorted(frameworks & {"WebKit", "WidgetKit", "AppIntents", "AuthenticationServices"}),
                  "signed entitlements: none (unsigned executable)")
            print(identifier, "ARM64", info["MinimumOSVersion"], point or "application")


def save(folder, name, data):
    path = folder / name
    require(not path.exists() or path.read_bytes() == data, f"Keep existing file {path}")
    path.write_bytes(data)
    path.with_suffix(".ipa.sha256").write_text(f"{digest(data)}  {name}\n", encoding="ascii")
    print(name, len(data), digest(data))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("artifact", type=Path)
    parser.add_argument("sha256")
    parser.add_argument("--out", type=Path, default=Path("dist"))
    args = parser.parse_args()
    archive = args.artifact.read_bytes()
    require(digest(archive) == args.sha256.removeprefix("sha256:"), "Unexpected artifact hash")
    with zipfile.ZipFile(io.BytesIO(archive)) as z:
        require(z.testzip() is None, "Invalid artifact CRC")
        ipa = z.read("Twitter-unsigned.ipa")
        require(digest(ipa) == z.read("Twitter-unsigned.ipa.sha256").decode().split()[0], "Unexpected IPA hash")
    check(ipa, True)
    args.out.mkdir(exist_ok=True, parents=True)
    save(args.out, "Twitter-0.9.2-16-unsigned.ipa", ipa)
    fallback = io.BytesIO()
    with zipfile.ZipFile(io.BytesIO(ipa)) as original, zipfile.ZipFile(fallback, "w") as compat:
        for item in original.infolist():
            if not item.filename.startswith(APP + "PlugIns/"):
                compat.writestr(item, original.read(item))
    check(fallback.getvalue(), False)
    save(args.out, "Twitter-0.9.2-16-basic-unsigned.ipa", fallback.getvalue())


if __name__ == "__main__":
    main()
