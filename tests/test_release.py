"""REL-01: version agreement, changelog notes and the reproducible release ZIP."""

from pathlib import Path
import hashlib
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import release  # noqa: E402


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
        release.check("1.0.0", root)
        self.assertEqual(release.notes("1.0.0", root), "- one\n")
        self.assertEqual(release.notes("0.2.0", root), "- old\n")

    def test_check_refuses_mismatches(self):
        root = self.fake("0.2.0", "## [1.0.0]\n\n- x\n")
        with self.assertRaisesRegex(ValueError, "plugin version is 0.2.0"):
            release.check("1.0.0", root)
        root = self.fake("1.0.0", "## [Unreleased]\n\n## [0.2.0]\n\n- x\n")
        with self.assertRaisesRegex(ValueError, "newest CHANGELOG.md release must be 1.0.0"):
            release.check("1.0.0", root)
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
