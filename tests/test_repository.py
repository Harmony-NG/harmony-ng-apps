"""Run with Python 3.11+ from a clean checkout, without credentials or devices."""

import hashlib
import json
from pathlib import Path
import plistlib
import subprocess
import sys
import tomllib
import unittest


ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "app"
SOURCE = json.loads((ROOT / "support/core/source.json").read_bytes())


class NativeApps(unittest.TestCase):
    def test_shared_crates_use_the_pinned_revisions(self):
        def pin(prefix=""):
            repo, rev = SOURCE[prefix + "repository"], SOURCE[prefix + "revision"]
            self.assertRegex(rev, r"^[0-9a-f]{40}$")
            return f"git+{repo}?rev={rev}#{rev}"

        fork, official = pin(), pin("official_")
        shared = {"hng-core", "hng-plugins", "hng-remotes", "hng-hub-account"}
        editor = {("hng-plugins", official), ("hng-remotes", fork)}
        phone = editor | {("hng-hub-account", fork)}
        # hng-core brings the fork's hng-plugins, next to the input editor's official one.
        with_core = editor | {(name, fork) for name in shared}
        for name, wanted in (("desktop", with_core), ("input-editor", editor),
                             ("gpui-ios", phone), ("gpui-android", with_core)):
            lock = tomllib.loads((APP / name / "Cargo.lock").read_text(encoding="utf8"))
            packages = lock["package"]
            with self.subTest(app=name):
                pinned = [(p["name"], p.get("source")) for p in packages if p["name"] in shared]
                self.assertCountEqual(pinned, wanted)
                if name == "gpui-ios":
                    gpui = [p for p in packages if p["name"] == "gpui"]
                    self.assertEqual(len(gpui), 1)
                    self.assertTrue(
                        gpui[0]["source"].startswith("git+https://github.com/Harmony-NG/gpui?")
                    )
                    self.assertTrue(gpui[0]["source"].endswith("#" + SOURCE["gpui_ios_revision"]))
                elif name == "gpui-android":
                    gpui = [p for p in packages if p["name"] == "gpui"]
                    self.assertEqual(len(gpui), 1)
                    self.assertEqual(
                        gpui[0]["source"],
                        "git+https://github.com/Harmony-NG/gpui?rev=16dce0b1ea4dd2328a11deb06196217edac3b2a2#16dce0b1ea4dd2328a11deb06196217edac3b2a2",
                    )

    def test_local_cargo_paths_stay_in_this_checkout(self):
        manifests = subprocess.check_output(
            ["git", "ls-files", "app/**/Cargo.toml"], cwd=ROOT, text=True
        ).splitlines()
        self.assertIn("app/desktop/Cargo.toml", manifests)

        def visit(data, manifest):
            if not isinstance(data, dict):
                return
            for key, value in data.items():
                if key == "path" and isinstance(value, str):
                    path = (manifest.parent / value).resolve()
                    self.assertTrue(path.is_relative_to(ROOT) and path.exists(), str(path))
                visit(value, manifest)

        for filename in manifests:
            manifest = ROOT / filename
            visit(tomllib.loads(manifest.read_text(encoding="utf8")), manifest)

    def test_support_files_match_core_blobs(self):
        for name, expected in SOURCE["snapshot_blobs"].items():
            data = (ROOT / name).read_bytes()
            digest = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
            self.assertEqual(digest, expected, name)

    def test_apple_targets_and_resources(self):
        ios = APP / "gpui-ios/ios"
        spec = (ios / "project.yml").read_text(encoding="utf8")
        self.assertIn("HARMONY_IOS_BUNDLE_ID: com.avias8.harmonyng\n", spec)
        self.assertIn("PRODUCT_BUNDLE_IDENTIFIER: $(HARMONY_IOS_BUNDLE_ID).watchkitapp", spec)
        self.assertIn("- target: HarmonyWatch\n        embed: true", spec)
        watch = plistlib.loads((ios / "Watch-Info.plist").read_bytes())
        self.assertEqual(watch["WKCompanionAppBundleIdentifier"], "$(HARMONY_IOS_BUNDLE_ID)")
        for file in ("Info.plist", "PrivacyInfo.xcprivacy", "simulator.entitlements"):
            self.assertIsInstance(plistlib.loads((ios / file).read_bytes()), dict)
        icon = "Assets.xcassets/AppIcon.appiconset/Harmony-NG.png"
        self.assertEqual((ios / icon).read_bytes(), (APP / "watchos/Watch" / icon).read_bytes())
        for path in ("launcher/ios/AppIcon-40x40@2x.png", "launcher/icon.icns",
                     "launcher/128x128@2x.png", "apple-shared/Package.swift",
                     "tvos/TV/HubAccess.swift", "device-library/Package.swift"):
            self.assertTrue((APP / path).is_file(), path)
        subprocess.run([sys.executable, APP / "apple-passwords/check_domains.py"], check=True)

    def test_no_device_payloads_or_signing_material(self):
        for name in subprocess.check_output(["git", "ls-files"], cwd=ROOT, text=True).splitlines():
            self.assertFalse(name.startswith(("payload/", "app/core/", "app/shell/", "app/ui/")), name)
            self.assertNotIn(Path(name).suffix.lower(), {
                ".p8", ".p12", ".mobileprovision", ".psr", ".jks", ".pem",
                ".keystore", ".ipa", ".apk", ".bin", ".img",
            }, name)


if __name__ == "__main__":
    unittest.main(verbosity=2)
