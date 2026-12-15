"""Check a CI artifact and extract unsigned packages. Does not sign or install."""
import argparse
import hashlib
import io
from pathlib import Path
import plistlib
import struct
import subprocess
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
    for name in ["HeaderScript", "TimelineScript", "ClassicPageScript", "ReadingScript", "BatchScript",
                 "MediaPageScript", "NavigationScript", "PlaybackScript", "UnreadScript", "ComposerScript"]:
        source = (root / (name + ".swift")).read_text(encoding="utf8").split('#"""')[1].split('"""#')[0].strip()
        require(source.encode("utf-8") in executable, "Mismatch in " + name)
    for symbol in [b"HomeReader", b"ReadingStore", b"window.__classicTimeline?.batch()", b"#1DA1F2"]:
        require(symbol in executable, "Missing " + symbol.decode())
    for stale in [b"window.runSampler", b"pair.latest.click()", b"trigger.click()", "Seguindo · ordem".encode(),
                  b"container.replaceChildren(...sorted.map", b"width:30px;height:25px;background:transparent"]:
        require(stale not in executable, "Obsolete implementation in app")
    print("Verified 10 embedded scripts, home reader, isolated bridge and bird asset")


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
            require(info["CFBundleShortVersionString"] == "0.8.1" and info["CFBundleVersion"] == "13", "Version")
            require(info["UIDeviceFamily"] == [1], "iPhone only")
            require(info.get("TwitterSourceRevision") == revision(), "Wrong commit " + identifier)
            if point:
                require(info["NSExtension"]["NSExtensionPointIdentifier"] == point, point)
            else:
                require(bool(info.get("NSPhotoLibraryAddUsageDescription")), "Photos add permission")
                require("espeluncatwitter" in info["CFBundleURLTypes"][0]["CFBundleURLSchemes"], "URL scheme")
            blob = package.read(base + info["CFBundleExecutable"])
            if not point:
                audit_sources(package, blob)
            magic, cpu, _, kind, count = struct.unpack_from("<IIIII", blob)
            require((magic, cpu, kind) == (0xfeedfacf, 0x100000c, 2), "Not an ARM64 executable")
            offset = 32
            for _ in range(count):
                cmd, length = struct.unpack_from("<II", blob, offset)
                require(cmd != 0x1d and length >= 8, "Unexpected signature or load command")
                offset += length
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
    save(args.out, "Twitter-0.8.1-13-unsigned.ipa", ipa)
    fallback = io.BytesIO()
    with zipfile.ZipFile(io.BytesIO(ipa)) as original, zipfile.ZipFile(fallback, "w") as compat:
        for item in original.infolist():
            if not item.filename.startswith(APP + "PlugIns/"):
                compat.writestr(item, original.read(item))
    check(fallback.getvalue(), False)
    save(args.out, "Twitter-0.8.1-13-basic-unsigned.ipa", fallback.getvalue())


if __name__ == "__main__":
    main()
