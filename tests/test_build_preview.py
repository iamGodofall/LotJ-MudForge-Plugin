"""The deck preview page (scripts/dev/build_preview.py): every console opens in it (DECK-20).

The page's stub and driver run in node against a fake browser: the hash
picks the scene and the console (#helm:sith), and the deck's own THEME menu
swaps the console in place and keeps it in the hash.
"""

import json
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts" / "dev"))
import build_preview  # noqa: E402

DATA = {
    "page": "<html><head><title>x</title></head><body><div id=deck></div></body></html>",
    "fixtures": {
        "ground": {"title": "Ground", "messages": [{"event": "view", "scene": "ground"}]},
        "helm": {"title": "Helm", "messages": [{"event": "view", "scene": "helm"}]},
    },
    "themes": {
        "neutral": {"event": "deckTheme", "id": "neutral", "hw": "freighter"},
        "sith": {"event": "deckTheme", "id": "sith", "hw": "sith"},
    },
}

class PreviewPageTests(unittest.TestCase):
    def setUp(self):
        if not shutil.which("node"):
            self.skipTest("node is not installed")

    def run_page(self, hash_, click=None):
        page = build_preview.wrap(DATA)
        script = r"""
const vm = require("vm");
const [html, hash, click] = JSON.parse(require("fs").readFileSync(0, "utf8"));
const got = [], urls = [];
const ctx = { console: { log: () => {} }, document: { title: "" }, location: { hash: hash, reload: () => got.push("reload") },
  history: { replaceState: (a, b, url) => { urls.push(url); ctx.location.hash = url; } } };
ctx.window = ctx; ctx.addEventListener = () => {};
vm.createContext(ctx);
const scripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m => m[1]);
vm.runInContext(scripts[0], ctx);
// The deck page registers its handler (LotjUi) before the driver plays.
ctx.mudforge.onMessage(message => got.push(message.event + ":" + (message.scene || message.id)));
vm.runInContext(scripts[scripts.length - 1], ctx);
if (click) ctx.mudforge.send("theme", { id: click });
process.stdout.write(JSON.stringify({ got, urls }));
"""
        result = subprocess.run(["node", "-e", script], input=json.dumps([page, hash_, click]),
                                capture_output=True, text=True, encoding="utf-8", check=True)
        return json.loads(result.stdout)

    def test_the_hash_picks_the_scene_and_the_console(self):
        out = self.run_page("#helm:sith")
        self.assertEqual(out["got"], ["view:helm", "deckTheme:sith"])

    def test_no_hash_is_ground_on_the_neutral_console(self):
        out = self.run_page("")
        self.assertEqual(out["got"], ["view:ground", "deckTheme:neutral"])

    def test_an_unknown_console_falls_back_to_neutral(self):
        out = self.run_page("#ground:nope")
        self.assertEqual(out["got"], ["view:ground", "deckTheme:neutral"])

    def test_the_theme_menu_swaps_the_console_and_keeps_it_in_the_hash(self):
        out = self.run_page("#helm", click="sith")
        self.assertEqual(out["got"], ["view:helm", "deckTheme:neutral", "deckTheme:sith"])
        self.assertEqual(out["urls"], ["#helm:sith"])

    def test_an_unknown_pick_changes_nothing(self):
        out = self.run_page("#helm", click="nope")
        self.assertEqual(out["got"], ["view:helm", "deckTheme:neutral"])
        self.assertEqual(out["urls"], [])


if __name__ == "__main__":
    unittest.main()
