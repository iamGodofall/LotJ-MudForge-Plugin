"""MAP-05: the Star Wars tileset is drawn by code in MudForge's map-art format.

MudForge's Graphical RPG tilesets are a pack.json plus a tiles.png of 16 x 16
ground tiles, 32 columns wide; each terrain names its floor tiles as
[first, count], and roofed or walled terrains add wall "top" and "front"
tiles as [first, count]. scripts/map/sw_tileset.py draws our own tiles in that
format and grid (no pixels of MudForge's art: its tilesets carry no licence).
"""
import json
import pathlib
import subprocess
import sys
import tempfile
import unittest

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts/map"))

import sw_tileset  # noqa: E402

OUT = ROOT / "assets/map-art/lotj"

# Every terrain MudForge's three built-in tilesets draw (Emberfall's pack.json,
# checked 2026-12-03), "notset" being the fallback for an unknown name.
MUDFORGE_TERRAINS = {
    "air", "beach", "building", "catacomb", "cave", "city", "cloud", "crystal", "darkforest",
    "desert", "dunes", "field", "forest", "hill", "hills", "ice", "inside", "jungle", "lava",
    "lightforest", "marsh", "metal", "mire", "mountain", "noswim", "notset", "ocean", "plateau",
    "river", "rock", "ruins", "sandy", "sewer", "shadow", "stream", "swamp", "swim", "taiga",
    "thickforest", "town", "tundra", "underground", "underwater", "wasteland", "water",
}
# MudForge's walled (roofed or town) terrains: they carry top and front tiles.
WALLED = {"building", "catacomb", "cave", "city", "inside", "metal", "notset", "ruins", "sewer",
          "town", "underground"}


def tile_range(entry):
    first, count = entry
    return range(first, first + count)


class PackFormatTest(unittest.TestCase):
    def setUp(self):
        self.pack = sw_tileset.build_pack()

    def test_header_matches_mudforge_format(self):
        self.assertEqual(self.pack["format"], 1)
        self.assertEqual(self.pack["id"], "lotj")
        self.assertEqual(self.pack["fallback"], "notset")
        self.assertEqual(self.pack["tiles"]["image"], "tiles.png")
        self.assertEqual(self.pack["tiles"]["columns"], 32)

    def test_every_mudforge_terrain_has_tiles(self):
        self.assertLessEqual(MUDFORGE_TERRAINS, set(self.pack["terrains"]))

    def test_walled_terrains_have_top_and_front(self):
        for name, entry in self.pack["terrains"].items():
            walled = "top" in entry
            self.assertEqual(walled, "front" in entry, name)
            if name in MUDFORGE_TERRAINS:
                self.assertEqual(walled, name in WALLED, name)

    def test_light_and_liquid_follow_the_mudforge_fields(self):
        for name, entry in self.pack["terrains"].items():
            self.assertIsInstance(entry["liquid"], bool, name)
            self.assertEqual(set(entry["light"]), {"ambient", "wall", "glow"}, name)
        for name in ("water", "ocean", "river", "stream", "swim", "noswim", "lava"):
            self.assertTrue(self.pack["terrains"][name]["liquid"], name)

    def test_tile_ranges_are_on_the_sheet_and_do_not_overlap(self):
        used = []
        count = self.pack["tiles"]["count"]
        for name, entry in self.pack["terrains"].items():
            for key in ("floor", "top", "front"):
                if key in entry:
                    self.assertGreaterEqual(entry[key][1], 1, name)
                    used.extend(tile_range(entry[key]))
        for place in self.pack["lotj"]["places"].values():
            used.append(place["tile"])
        self.assertEqual(sorted(used), list(range(count)))

    def test_lotj_terrains_say_what_mudforge_draws_them_as(self):
        lotj = self.pack["lotj"]["terrains"]
        for name in ("spaceport", "hangar", "cantina", "ship", "cockpit", "space", "academy"):
            self.assertIn(name, self.pack["terrains"])
            self.assertIn(lotj[name], MUDFORGE_TERRAINS, name)

    def test_lotj_places_cover_the_room_tags(self):
        # LotJ HELP 8 room tags, plus the places the deck shows.
        places = self.pack["lotj"]["places"]
        for name in ("hotel", "bank", "bacta", "library", "workshop", "locker", "shop",
                     "cantina", "hangar", "spaceport", "academy"):
            self.assertIn(name, places)
            self.assertTrue(places[name]["label"], name)


class GameDataKeysTest(unittest.TestCase):
    """DATA-02 (docs/data-request/schema.md): rooms carry `sector` and `services`,
    areas carry `theme`. The pack maps each value to one of its own tiles."""

    def setUp(self):
        self.pack = sw_tileset.build_pack()
        self.lotj = self.pack["lotj"]

    def test_every_schema_sector_has_a_terrain(self):
        for sector in ("inside", "city", "field", "forest", "hills", "mountain", "water", "underwater",
                       "air", "desert", "swamp", "water_swim", "water_noswim", "oceanfloor",
                       "underground", "dunno"):
            self.assertIn(self.lotj["sectors"][sector], self.pack["terrains"], sector)

    def test_every_terrain_name_is_its_own_sector(self):
        for name in self.pack["terrains"]:
            self.assertEqual(self.lotj["sectors"][name], name)

    def test_every_schema_theme_has_a_terrain(self):
        for theme in ("city", "spaceport", "cantina", "jungle", "desert", "swamp", "ice", "forest",
                      "mountains", "underground", "station", "ship", "ruins"):
            self.assertIn(self.lotj["themes"][theme], self.pack["terrains"], theme)

    def test_every_schema_service_has_a_sign(self):
        for service in ("shop", "bank", "workshop", "hotel", "garage", "shipyard", "hospital", "bacta",
                        "library", "locker"):
            self.assertIn(self.lotj["services"][service], self.lotj["places"], service)

    def test_pick_lets_the_theme_dress_its_own_kind_of_room(self):
        pick = sw_tileset.pick_terrain
        self.assertEqual(pick(self.pack, "inside", "cantina"), "cantina")  # a cantina's rooms
        self.assertEqual(pick(self.pack, "city", "spaceport"), "spaceport")
        self.assertEqual(pick(self.pack, "inside", "station"), "metal")  # a station's corridors
        self.assertEqual(pick(self.pack, "desert", "spaceport"), "desert")  # the sand outside
        self.assertEqual(pick(self.pack, "water_swim", None), "swim")
        self.assertEqual(pick(self.pack, None, "jungle"), "jungle")
        self.assertEqual(pick(self.pack, "Inside", "Cantina"), "cantina")  # any case
        self.assertEqual(pick(self.pack, "unheard of", "nor this"), "notset")
        self.assertEqual(pick(self.pack, None, None), "notset")


class SheetTest(unittest.TestCase):
    def setUp(self):
        self.pack = sw_tileset.build_pack()
        self.sheet = sw_tileset.render_sheet(self.pack)

    def test_sheet_is_the_grid_the_pack_says(self):
        rows = -(-self.pack["tiles"]["count"] // 32)
        self.assertEqual(self.sheet.size, (32 * 16, rows * 16))
        self.assertEqual(self.sheet.mode, "RGBA")

    def test_render_is_deterministic(self):
        again = sw_tileset.render_sheet(sw_tileset.build_pack())
        self.assertEqual(self.sheet.tobytes(), again.tobytes())

    def tile(self, index):
        x, y = (index % 32) * 16, (index // 32) * 16
        return self.sheet.crop((x, y, x + 16, y + 16))

    def test_ground_tiles_are_opaque_and_places_are_not_blank(self):
        for name, entry in self.pack["terrains"].items():
            for key in ("floor", "top", "front"):
                for index in tile_range(entry.get(key, (0, 0))):
                    alpha = self.tile(index).getchannel("A").getextrema()
                    self.assertEqual(alpha, (255, 255), (name, key, index))
        for name, place in self.pack["lotj"]["places"].items():
            alpha = self.tile(place["tile"]).getchannel("A").getextrema()
            self.assertEqual(alpha[1], 255, name)

    def test_terrains_do_not_share_a_drawing(self):
        seen = {}
        for name, entry in self.pack["terrains"].items():
            first = self.tile(entry["floor"][0]).tobytes()
            self.assertNotIn(first, seen, (name, seen.get(first)))
            seen[first] = name

    def test_floor_variants_differ(self):
        for name, entry in self.pack["terrains"].items():
            first, count = entry["floor"]
            drawings = {self.tile(i).tobytes() for i in range(first, first + count)}
            self.assertEqual(len(drawings), count, name)


class OutputTest(unittest.TestCase):
    def test_committed_files_are_current(self):
        result = subprocess.run([sys.executable, "scripts/map/sw_tileset.py", "--check"],
                                cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_check_fails_on_a_stale_sheet(self):
        with tempfile.TemporaryDirectory() as tmp:
            sw_tileset.write(pathlib.Path(tmp))
            self.assertEqual(sw_tileset.stale(pathlib.Path(tmp)), [])
            Image.new("RGBA", (16, 16)).save(pathlib.Path(tmp) / "tiles.png")
            self.assertEqual(sw_tileset.stale(pathlib.Path(tmp)), ["tiles.png"])
            (pathlib.Path(tmp) / "pack.json").unlink()
            self.assertEqual(sw_tileset.stale(pathlib.Path(tmp)), ["pack.json", "tiles.png"])

    def test_preview_names_every_tile(self):
        pack = json.loads((OUT / "pack.json").read_text(encoding="utf-8"))
        html = (OUT / "preview.html").read_text(encoding="utf-8")
        self.assertIn("url(tiles.png)", html)
        for name in pack["terrains"]:
            self.assertIn('data-terrain="%s"' % name, html)
        for name in pack["lotj"]["places"]:
            self.assertIn('data-place="%s"' % name, html)
        self.assertIn("No AI image generation", html)
        self.assertNotIn("<script src=", html)  # self-contained: opens from the file system


if __name__ == "__main__":
    unittest.main()
