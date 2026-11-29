"""HUD-04: every opponent quick action is a direct combat command of the help reference."""

from pathlib import Path
import json
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "src/domain/opponent-panel.lua"
REFERENCE = json.loads((ROOT / "docs/reference/lotj-commands.json").read_text(encoding="utf-8"))
CATALOG = json.loads((ROOT / "docs/ui/command-ui.json").read_text(encoding="utf-8"))
ACTION = re.compile(r'\{ id = "([^"]+)", label = "([^"]+)", command = "([^"]+)", topic = "([^"]+)" \}')


class OpponentActionTests(unittest.TestCase):
    def test_actions_come_from_the_help(self):
        actions = ACTION.findall(MODULE.read_text(encoding="utf-8"))
        self.assertEqual(len(actions), 6)
        topics = {t["topic"]: t for t in REFERENCE["topics"]}
        entries = {e["topic"]: e for e in CATALOG["entries"]}
        for _, _, command, topic in actions:
            with self.subTest(command=command):
                self.assertIn(topic, topics)
                self.assertTrue(topics[topic]["is_command"])
                words = [s.split()[0].lower() for s in topics[topic]["syntax"]]
                self.assertIn(command, words, "the command is the help syntax word")
                self.assertEqual(entries[topic]["pattern"], "direct", "no argument needed")
                self.assertEqual(entries[topic]["station"], "combat")


if __name__ == "__main__":
    unittest.main()
