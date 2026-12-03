#!/usr/bin/env python3
"""Build the deck preview: the real widget page fed by fixture scenarios.

scripts/dev/preview/build.lua renders the deck widget's own HTML (kit, own
terminal, deck) and runs each fixture through the real deck use case. This
script wraps that into one page with a stand-in for MudForge's widget bridge,
so the preview is exactly what the plugin draws. The URL hash picks the
scenario (#ground, #helm, #docked, #empty) and the console (#helm:sith, any
deck-themes.lua id); the deck's THEME menu swaps the console in place.

    python scripts/dev/build_preview.py            # writes scratch/preview/deck.html
    python scripts/dev/build_preview.py --serve    # and serves it on http://127.0.0.1:8790/deck.html
"""

import argparse
import functools
import http.server
import json
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FIXTURES = ["ground", "helm", "docked", "empty"]
OUT = ROOT / "scratch" / "preview" / "deck.html"

STUB = """<script>
var __lotjHandler = null, __lotjSent = [];
window.mudforge = {
  send: function (event, data) {
    __lotjSent.push([event, data]); console.log("send", event, JSON.stringify(data));
    if (event === "theme" && window.__lotjTheme) window.__lotjTheme(data && data.id);
  },
  onMessage: function (fn) { __lotjHandler = fn; }
};
</script>"""

DRIVER = """<script>
(function () {
  var FIXTURES = %s, THEMES = %s;
  // #scene:console, e.g. #helm:sith.
  var hash = (location.hash || "#ground").slice(1).split(":");
  var scene = FIXTURES[hash[0]] ? hash[0] : "ground", console_ = THEMES[hash[1]] ? hash[1] : "neutral";
  // The deck's THEME menu: the deck's own theme message, kept in the hash.
  window.__lotjTheme = function (id) {
    if (!THEMES[id]) return;
    __lotjHandler(THEMES[id]);
    history.replaceState(null, "", "#" + scene + ":" + id);
  };
  function play() {
    var fixture = FIXTURES[scene];
    document.title = "LOTJ deck preview · " + fixture.title;
    fixture.messages.forEach(function (message) { __lotjHandler(message); });
    __lotjHandler(THEMES[console_]);
  }
  // Line ids repeat between scenarios: a switch starts a fresh page.
  window.addEventListener("hashchange", function () { location.reload(); });
  play();
})();
</script>"""


def lua() -> str:
    for name in ("lua54", "lua5.4", "lua", "lua51", "lua5.1"):
        if shutil.which(name):
            return name
    raise SystemExit("no Lua interpreter found (lua54, lua or lua51)")


def build(fixtures=FIXTURES) -> str:
    result = subprocess.run([lua(), "scripts/dev/preview/build.lua", *fixtures], cwd=ROOT,
                            capture_output=True, text=True, encoding="utf-8", check=True)
    return wrap(json.loads(result.stdout))


def wrap(data: dict) -> str:
    """The deck page with the bridge stub and the scenario/console driver."""
    page = data["page"].replace("<head>", "<head>" + STUB, 1)
    driver = DRIVER % (json.dumps(data["fixtures"]), json.dumps(data["themes"]))
    return page.replace("</body>", driver + "</body>", 1)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--serve", action="store_true", help="serve the page on 127.0.0.1:8790")
    args = parser.parse_args()
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(build(), encoding="utf-8")
    print(args.out)
    if args.serve:
        handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(args.out.parent))
        print(f"http://127.0.0.1:8790/{args.out.name}#ground  (#helm, #docked, #empty; #helm:sith for a console)", flush=True)
        http.server.ThreadingHTTPServer(("127.0.0.1", 8790), handler).serve_forever()


if __name__ == "__main__":
    main()
