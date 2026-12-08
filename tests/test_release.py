"""REL-01: version agreement, changelog notes and the reproducible release ZIP."""

from pathlib import Path
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import release  # noqa: E402
import build_preview_zip  # noqa: E402

REQUIRED = ("id", "name", "version", "author", "description", "downloadUrl")
CATEGORIES = {"widgets", "automation", "ui-enhancement", "mapping", "combat", "roleplay",
              "utilities", "themes", "development"}


class ReleaseTests(unittest.TestCase):
    def fake(self, version, changelog):
        root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, root)
        (root / "src").mkdir()
        (root / "src/lotj.lua").write_text(f'plugin = {{\n  version     = "{version}",\n}}\n', encoding="utf-8")
        (root / "CHANGELOG.md").write_text(changelog, encoding="utf-8")
        return root

    def test_check_accepts_matching_version_and_newest_release(self):
        root = self.fake("1.0.0", "# C\n\n## [1.0.0] - 2026-12-01\n\n- one\n\n## [0.2.0]\n\n- old\n")
        release.check("1.0.0", root, repository=False)
        self.assertEqual(release.notes("1.0.0", root), "- one\n")
        self.assertEqual(release.notes("0.2.0", root), "- old\n")

    def test_check_refuses_mismatches(self):
        root = self.fake("0.2.0", "## [1.0.0]\n\n- x\n")
        with self.assertRaisesRegex(ValueError, "plugin version is 0.2.0"):
            release.check("1.0.0", root, repository=False)
        root = self.fake("1.0.0", "## [Unreleased]\n\n## [0.2.0]\n\n- x\n")
        with self.assertRaisesRegex(ValueError, "newest CHANGELOG.md release must be 1.0.0"):
            release.check("1.0.0", root, repository=False)
        with self.assertRaisesRegex(ValueError, "no release 9.9.9"):
            release.notes("9.9.9", root)
        self.assertEqual(release.notes("0.2.0", self.fake("0.2.0", "## [0.2.0]")), "\n")
        (root / "src/lotj.lua").write_text("plugin = {}\n", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "no plugin version"):
            release.plugin_version(root)

    def test_repository_version_has_changelog_notes(self):
        version = release.plugin_version()
        self.assertTrue(release.notes(version).strip(), "the current version needs CHANGELOG notes")

    def test_build_is_reproducible_and_hashed(self):
        out = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, out)
        first = release.build(out / "a")
        second = release.build(out / "b")
        self.assertEqual(first.read_bytes(), second.read_bytes())
        digest = hashlib.sha256(first.read_bytes()).hexdigest()
        self.assertEqual((out / "a" / (first.name + ".sha256")).read_text(), f"{digest}  {first.name}\n")
        self.assertEqual(first.name, f"LOTJ-Companion-{release.plugin_version()}.zip")

    def test_plugins_json_lists_the_plugin_version(self):
        """MudForge guide 16.6: required fields, a 64-hex sha256, a known category."""
        release.check_index(ROOT, hashes=False)
        index = json.loads((ROOT / "plugins.json").read_text(encoding="utf-8"))
        self.assertEqual(index["schemaVersion"], 1)
        [listing] = index["plugins"]
        for field in REQUIRED:
            self.assertIsInstance(listing[field], str)
            self.assertTrue(listing[field].strip(), field)
        version = release.plugin_version()
        self.assertEqual(listing["version"], version)
        self.assertEqual(listing["downloadUrl"],
                         "https://github.com/maxjonata/LotJ-MudForge-Plugin/releases/download/"
                         f"v{version}/LOTJ-Companion-{version}.json")
        self.assertEqual(listing["format"], "json")
        self.assertRegex(listing["sha256"], r"^[0-9a-f]{64}$")
        self.assertIn(listing["category"], CATEGORIES)
        self.assertLess(listing["size"], 5 * 1024 * 1024)

    def test_stale_plugins_json_is_refused(self):
        root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, root)
        (root / "src").mkdir()
        shutil.copy(ROOT / "src/lotj.lua", root / "src/lotj.lua")
        stale = json.loads((ROOT / "plugins.json").read_text(encoding="utf-8"))
        stale["plugins"][0]["version"] = "0.0.1"
        (root / "plugins.json").write_text(json.dumps(stale), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "does not list version"):
            release.check_index(root, hashes=False)
        (root / "plugins.json").unlink()
        with self.assertRaisesRegex(ValueError, "plugins.json is missing"):
            release.check_index(root, hashes=False)

    def test_record_is_a_multi_file_plugin_with_lf_line_ends(self):
        record = json.loads(release.record())
        files = build_preview_zip.plugin_files()
        self.assertEqual(record["id"], "lotj")
        self.assertEqual(record["version"], release.plugin_version())
        main = files["LOTJ Companion.lua"].decode("utf-8").replace("\r\n", "\n")
        self.assertEqual(record["script"], main)
        self.assertEqual(len(record["files"]), len(files) - 1)
        for path, source in record["files"].items():
            self.assertRegex(path, r"^src/[A-Za-z0-9_/-]+\.lua$")
            self.assertNotIn("\r", source)
            self.assertIn(f'loadModule("{path}")', record["script"])
        self.assertEqual(release.record(), release.record())

    def test_record_hash_ignores_crlf_checkouts(self):
        lf = {"LOTJ Companion.lua": b"a\nb\n", "LOTJ Companion/src/domain/x.lua": b"x\n"}
        crlf = {name: data.replace(b"\n", b"\r\n") for name, data in lf.items()}
        original = build_preview_zip.plugin_files
        self.addCleanup(setattr, build_preview_zip, "plugin_files", original)
        build_preview_zip.plugin_files = lambda root=ROOT: dict(lf)
        first = release.record()
        build_preview_zip.plugin_files = lambda root=ROOT: dict(crlf)
        self.assertEqual(release.record(), first)

    def test_build_writes_the_record_plugins_json_hashes(self):
        out = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, out)
        release.build(out)
        version = release.plugin_version()
        data = (out / f"LOTJ-Companion-{version}.json").read_bytes()
        self.assertEqual(data, release.record())
        self.assertEqual(release.index()["plugins"][0]["sha256"], hashlib.sha256(data).hexdigest())

    def test_cli(self):
        script = str(ROOT / "scripts/release.py")
        result = subprocess.run([sys.executable, script, "check", "0.0.1"], capture_output=True, text=True)
        self.assertEqual(result.returncode, 1)
        self.assertIn("expected 0.0.1", result.stderr)
        result = subprocess.run([sys.executable, script, "notes", release.plugin_version()],
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)


if __name__ == "__main__":
    unittest.main()
