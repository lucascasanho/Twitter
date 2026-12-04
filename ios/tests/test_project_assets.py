import json
import re
import struct
import unittest
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "ios" / "Twitter" / "Assets.xcassets"
APP_ICON_SET = ASSETS / "AppIcon.appiconset"


class ProjectAssetTests(unittest.TestCase):
    def test_asset_catalog_file_references_exist(self):
        manifests = list(ASSETS.rglob("Contents.json"))
        self.assertTrue(manifests, "No asset catalog manifests found")

        for manifest_path in manifests:
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
            for image in manifest.get("images", []):
                filename = image.get("filename")
                if filename:
                    self.assertTrue(
                        (manifest_path.parent / filename).is_file(),
                        f"Missing asset referenced by {manifest_path}: {filename}",
                    )

    def test_app_icon_is_single_size_opaque_1024_png(self):
        manifest = json.loads((APP_ICON_SET / "Contents.json").read_text(encoding="utf-8"))
        self.assertEqual(len(manifest["images"]), 1)
        image = manifest["images"][0]
        self.assertEqual(image["idiom"], "universal")
        self.assertEqual(image["platform"], "ios")
        self.assertEqual(image["size"], "1024x1024")

        png = (APP_ICON_SET / image["filename"]).read_bytes()
        self.assertEqual(png[:8], b"\x89PNG\r\n\x1a\n")
        width, height, bit_depth, color_type = struct.unpack(">IIBB", png[16:26])
        self.assertEqual((width, height, bit_depth, color_type), (1024, 1024, 8, 2))

        offset = 8
        image_data = bytearray()
        found_end = False
        while offset < len(png):
            length = struct.unpack(">I", png[offset : offset + 4])[0]
            chunk_type = png[offset + 4 : offset + 8]
            chunk_data = png[offset + 8 : offset + 8 + length]
            chunk_crc = struct.unpack(">I", png[offset + 8 + length : offset + 12 + length])[0]
            self.assertEqual(chunk_crc, zlib.crc32(chunk_type + chunk_data) & 0xFFFFFFFF)
            if chunk_type == b"IDAT":
                image_data.extend(chunk_data)
            offset += 12 + length
            if chunk_type == b"IEND":
                found_end = True
                break

        self.assertTrue(found_end)
        self.assertEqual(offset, len(png))
        self.assertEqual(len(zlib.decompress(image_data)), 1024 * (1 + 1024 * 3))

    def test_xcodegen_identity_icon_and_release_settings(self):
        spec = (ROOT / "ios" / "project.yml").read_text(encoding="utf-8")
        self.assertRegex(spec, r"(?m)^  bundleIdPrefix: social\.espelunca$")
        self.assertRegex(spec, r"(?m)^        PRODUCT_BUNDLE_IDENTIFIER: social\.espelunca\.twitter$")
        self.assertRegex(spec, r"(?m)^        INFOPLIST_KEY_CFBundleDisplayName: Twitter$")
        self.assertRegex(spec, r"(?m)^        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon$")
        self.assertRegex(spec, r"(?m)^  Release: release$")
        self.assertRegex(spec, r"(?m)^          SWIFT_OPTIMIZATION_LEVEL: "-O"$")
        self.assertIn("- path: Twitter", spec)


if __name__ == "__main__":
    unittest.main()
