"""The starter map module is generated from the MudForge export of upstream
lotj-mudlet-ui src/resources/starter-map.dat (HOLOMAP)."""
import pathlib
import subprocess
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts/map"))

import build_starter_map  # noqa: E402

EXPORT = build_starter_map.load(build_starter_map.SOURCE)


class BuildStarterMapTest(unittest.TestCase):
    def test_module_is_current(self):
        result = subprocess.run([sys.executable, "scripts/map/build_starter_map.py", "--check"],
                                cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_keeps_only_static_fields_of_starter_rooms(self):
        rooms = build_starter_map.rooms(EXPORT)
        self.assertEqual(len(rooms), 173)
        nums = [room["num"] for room in rooms]
        self.assertEqual(nums, sorted(nums))
        allowed = {"num", "name", "zone", "terrain", "x", "y", "z", "exits", "symbol", "doors", "stubs"}
        for room in rooms:
            self.assertLessEqual(set(room), allowed, room["num"])
            self.assertEqual(room["zone"], "Ring of Kafrene")

    def test_rooms_the_player_walked_into_are_not_starter_data(self):
        # 400, 561 and 562 carry visit counts and default terrain: the
        # automapper wrote them in a live session, outside the starter frame.
        nums = {room["num"] for room in build_starter_map.rooms(EXPORT)}
        self.assertFalse({400, 561, 562} & nums)

    def test_unknown_exits_are_dropped(self):
        room = {"num": 1, "name": "A", "zone": "Z", "terrain": "-1", "x": 0, "y": 0, "z": 0,
                "exits": {"n": -1, "s": 2}}
        self.assertEqual(build_starter_map.rooms({"rooms": [room]})[0]["exits"], {"s": 2})

    def test_lua_strings_are_escaped(self):
        self.assertEqual(build_starter_map.lua_string('a "b"\\\n'), '"a \\"b\\"\\\\\\n"')

    def test_header_marks_the_file_generated_and_names_its_source(self):
        text = build_starter_map.render(build_starter_map.rooms(EXPORT))
        self.assertIn("GENERATED", text.splitlines()[0])
        self.assertIn("starter-map.dat", text)
        self.assertIn("scripts/map/build_starter_map.py", text)


if __name__ == "__main__":
    unittest.main()
