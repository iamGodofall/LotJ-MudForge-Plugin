"""The Holocron catalog is generated from the help metadata (ONB-03)."""
import json
import pathlib
import subprocess
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts/ui"))

import build_holocron  # noqa: E402

REFERENCE = json.loads((ROOT / "docs/reference/lotj-commands.json").read_text(encoding="utf-8"))
CATALOG = json.loads((ROOT / "docs/ui/command-ui.json").read_text(encoding="utf-8"))


class BuildHolocronTest(unittest.TestCase):
    def test_module_is_current(self):
        result = subprocess.run([sys.executable, "scripts/ui/build_holocron.py", "--check"],
                                cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_every_topic_once_with_its_page(self):
        data = build_holocron.build(REFERENCE, CATALOG)
        self.assertEqual(len(data["topics"]), len(REFERENCE["topics"]))
        urls = {data["base"] + t["q"] for t in data["topics"]}
        self.assertEqual(urls, {e["url"] for e in REFERENCE["topics"]})
        self.assertEqual(sum(c["count"] for c in data["categories"]), len(data["topics"]))

    def test_categories(self):
        data = build_holocron.build(REFERENCE, CATALOG)
        cats = data["categories"]
        by_topic = {t["t"]: cats[t["c"] - 1]["id"] for t in data["topics"]}
        self.assertEqual(by_topic["DATAMEM"], "datapad", "a command goes to its station")
        guides = [c["id"] for c in cats if c["group"] == "GUIDES"]
        self.assertEqual(guides[-1], "guide-general")
        for topic in data["topics"]:
            self.assertEqual(set(topic), {"c", "t", "h", "q", "s"}, "metadata only")
            for target in topic["s"]:
                self.assertTrue(1 <= target <= len(data["topics"]))

    def test_rejects_a_foreign_url(self):
        broken = {"topics": [dict(REFERENCE["topics"][0], url="https://example.com/x")]}
        with self.assertRaises(ValueError):
            build_holocron.build(broken, CATALOG)

    def test_see_also_strips_help_and_skips_self(self):
        topics = [
            {"topic": "A", "keywords": ["A"], "see_also": ["HELP B", "A", "C"], "url": build_holocron.BASE + "A",
             "inferred_tags": ["ship"]},
            {"topic": "B", "keywords": [], "see_also": [], "url": build_holocron.BASE + "B", "inferred_tags": []},
        ]
        data = build_holocron.build({"topics": topics}, {"entries": []})
        first = next(t for t in data["topics"] if t["t"] == "A")
        self.assertEqual([data["topics"][i - 1]["t"] for i in first["s"]], ["B"])
        cats = data["categories"]
        self.assertEqual(cats[first["c"] - 1]["id"], "guide-ship")


if __name__ == "__main__":
    unittest.main()
