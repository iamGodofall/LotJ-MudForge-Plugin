// Room panel page script (ROOM-01) on top of the UI kit script: Lua room
// snapshots render the name, meta, description and exit buttons; an exit
// button posts one move.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const LUA = "src/widgets/lotj-room-panel.lua";
const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
const env = sandbox(body);
widgetScript.run("src/widgets/lotj-ui-kit.lua", env);
widgetScript.run(LUA, env);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);

assert.deepEqual(take(), [["ready", {}]]);
console.log("PASS: the page says ready once");

env.receive({ event: "room", room: {
  name: "Docking Bay 7", planet: "Tatooine", vnum: 100,
  description: ["Sand drifts in.", "Ships wait."],
  exits: [{ dir: "north", short: "n" }, { dir: "up", short: "u" }],
} });
assert.equal($("room-name").textContent, "Docking Bay 7");
assert.equal($("room-meta").textContent, "TATOOINE · #100");
assert.deepEqual($("room-desc").children.map(p => p.textContent), ["Sand drifts in.", "Ships wait."]);
const exits = $("room-exits").children;
assert.deepEqual(exits.map(b => b.textContent), ["N", "U"]);
assert.equal(exits[0].getAttribute("data-dir"), "north");
exits[1].click();
assert.deepEqual(take(), [["move", { dir: "up" }]]);
console.log("PASS: name, meta, description and exits render; an exit posts move");

env.receive({ event: "room", room: { vnum: 0 } });
assert.equal($("room-name").textContent, "NO ROOM DATA");
assert.equal($("room-meta").textContent, "#0");
assert.equal($("room-desc").children.length, 0);
assert.equal($("room-exits").children.length, 0);
env.receive({ event: "room" });
assert.equal($("room-meta").textContent, "-");
env.receive({ event: "theme", vars: {} });
env.receive(null);
env.receive({ event: "other" });
assert.deepEqual(take(), []);
console.log("PASS: empty rooms clear the panel; other messages are ignored");
