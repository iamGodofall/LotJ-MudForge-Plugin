"""The card generators draw into one local HTML gallery, not Figma (DECK-24)."""

from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
CARDS = ROOT / "scripts/ui/cards"


class CardsGalleryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        page = Path(cls.tmp.name) / "cards.html"
        subprocess.run([sys.executable, "-W", "ignore", str(CARDS / "build_gallery.py"), "--out", str(page)],
                       cwd=ROOT, check=True, capture_output=True)
        cls.html = page.read_text(encoding="utf-8")
        cls.svgs = sorted(p.stem for p in (page.parent / "cards").glob("*.svg"))

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_every_card_is_on_the_page(self):
        self.assertTrue(self.svgs)
        for stem in self.svgs:
            self.assertIn(f'id="{stem}"', self.html, stem)
            self.assertIn(f'src="cards/{stem}.svg"', self.html, stem)

    def test_every_generator_draws(self):
        for prefix, least in (("fig04_", 1), ("fig05_", 1), ("fig06_", 1), ("mob_", 3), ("se_", 31)):
            self.assertGreaterEqual(len([s for s in self.svgs if s.startswith(prefix)]), least, prefix)

    def test_sections_follow_the_phases(self):
        heads = re.findall(r"<h2>([^<]+)</h2>", self.html)
        self.assertEqual(heads, ["FIG-04 · Sheet, gear, combat, Force and medical",
                                 "FIG-05 · Trade, workshop, slicer, droids and datapad",
                                 "FIG-06 · Clan, planets, events, welcome and system",
                                 "FIG-04..06 · Mobile 390 (replaced)", "FIG-07 · iPhone SE 375×667"])

    def test_nothing_points_at_figma(self):
        # Figma is retired; only the changelog's history and these guards may name it.
        keep = {"CHANGELOG.md", "tests/test_cards_gallery.py", "tests/test_command_ui_catalog.py"}
        files = subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, check=True, capture_output=True).stdout.decode().split("\0")
        for name in files:
            path = ROOT / name
            if not name or name in keep or not path.is_file() or path.suffix not in (".py", ".md", ".lua", ".js", ".json", ".yml"):
                continue
            self.assertNotIn("figma", path.read_text(encoding="utf-8", errors="replace").lower(), name)


if __name__ == "__main__":
    unittest.main()
