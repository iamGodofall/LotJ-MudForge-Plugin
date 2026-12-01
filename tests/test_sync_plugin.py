"""scripts/dev/sync_plugin.py: changed files only, main file last and always
rewritten when anything changed (hot reload), stale files reported."""

import shutil
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts" / "dev"))
import sync_plugin  # noqa: E402

MAIN = sync_plugin.MAIN


class SyncTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.root = self.tmp / "repo"
        shutil.copytree(ROOT / "src", self.root / "src")
        self.dest = self.tmp / "plugins"

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def test_first_sync_writes_everything_main_last(self):
        written = sync_plugin.sync(self.dest, self.root)
        self.assertEqual(written[-1], MAIN)
        self.assertEqual(len(written), len(sync_plugin.plugin_files(self.root)))
        self.assertTrue((self.dest / MAIN).is_file())

    def test_no_change_writes_nothing(self):
        sync_plugin.sync(self.dest, self.root)
        self.assertEqual(sync_plugin.sync(self.dest, self.root), [])

    def test_module_change_rewrites_module_then_main(self):
        sync_plugin.sync(self.dest, self.root)
        module = self.root / "src/domain/deck.lua"
        module.write_bytes(module.read_bytes() + b"\n-- changed\n")
        self.assertEqual(sync_plugin.sync(self.dest, self.root), [f"{sync_plugin.NAME}/src/domain/deck.lua", MAIN])

    def test_force_resaves_everything(self):
        sync_plugin.sync(self.dest, self.root)
        self.assertEqual(len(sync_plugin.sync(self.dest, self.root, force=True)), len(sync_plugin.plugin_files(self.root)))

    def test_stale_files_are_reported_not_deleted(self):
        sync_plugin.sync(self.dest, self.root)
        old = self.dest / sync_plugin.NAME / "src/domain/gone.lua"
        old.write_text("return {}")
        self.assertEqual(sync_plugin.stale(self.dest, self.root), [f"{sync_plugin.NAME}/src/domain/gone.lua"])
        self.assertTrue(old.exists())
        self.assertEqual(sync_plugin.stale(self.tmp / "empty", self.root), [])

    def test_snapshot_sees_changes(self):
        before = sync_plugin.snapshot(self.root)
        (self.root / "src/domain/new.lua").write_text("return {}")
        self.assertNotEqual(before, sync_plugin.snapshot(self.root))


if __name__ == "__main__":
    unittest.main()
