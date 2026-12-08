"""ART-01: the canopy art module matches assets/art/canopy, and each painting keeps its prompt."""

import base64
import json
from pathlib import Path
import re
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets" / "art" / "canopy"
UI = ROOT / "src" / "adapters" / "ui"
MODULE = UI / "lotj-canopy-art.lua"
MUDFORGE_MODULE_LIMIT = 1_000_000  # MudForge refuses a plugin whose module file is over 1 MB (guide 16.4)


def parts():
    return sorted(UI.glob("lotj-canopy-art-*.lua"), key=lambda p: int(p.stem.rsplit("-", 1)[1]))


class CanopyArtTests(unittest.TestCase):
    def test_the_module_is_current(self):
        result = subprocess.run([sys.executable, str(ROOT / "scripts" / "ui" / "embed_canopy_art.py"), "--check"],
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_each_part_fits_in_a_mudforge_module_file(self):
        self.assertTrue(parts(), "the paintings live in lotj-canopy-art-<n>.lua parts")
        for path in [MODULE] + parts():
            self.assertLess(path.stat().st_size, MUDFORGE_MODULE_LIMIT, path.name)

    def test_the_plugin_loads_every_part_in_order(self):
        entry = (ROOT / "src" / "lotj.lua").read_text(encoding="utf-8")
        loaded = re.findall(r'loadModule\("src/adapters/ui/(lotj-canopy-art-\d+)\.lua"\)', entry)
        self.assertEqual(loaded, [p.stem for p in parts()])

    def test_each_painting_is_embedded_byte_for_byte(self):
        text = "".join(p.read_text(encoding="utf-8") for p in parts())
        for path in sorted(ASSETS.glob("*.webp")):
            match = re.search(r'\[data-hw="%s"\] \.cp-art\{background-image:url\("data:image/webp;base64,([A-Za-z0-9+/=]+)"\)'
                              % re.escape(path.stem), text)
            self.assertIsNotNone(match, path.name)
            self.assertEqual(base64.b64decode(match.group(1)), path.read_bytes(), path.name)

    def test_each_painting_keeps_its_prompt(self):
        manifest = {entry["file"]: entry for entry in json.loads((ASSETS / "manifest.json").read_text(encoding="utf-8"))}
        for path in ASSETS.glob("*.webp"):
            self.assertIn(path.name, manifest)
            self.assertTrue(manifest[path.name]["prompt"].strip(), path.name)
            self.assertTrue(manifest[path.name]["model"].startswith("recraft"), path.name)


if __name__ == "__main__":
    unittest.main()
