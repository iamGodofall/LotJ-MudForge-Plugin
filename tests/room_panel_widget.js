// Room panel page script (ROOM-01) on top of the UI kit script: Lua room
// snapshots render the name, meta, description and exit buttons; an exit
// button posts one move.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");
const locale = require("./support/locale.js");

const LUA = "src/adapters/ui/lotj-room-panel.lua";
const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
const env = locale.install(sandbox(body));
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
widgetScript.run(LUA, env);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);

assert.deepEqual(take(), [["ready", {}]]);
console.log("PASS: the page says ready once");

env.receive({ event: "room", room: {
  name: "Docking Bay 7", planet: "Tatooine", vnum: 100,
  description: ["Sand drifts in.", "Ships wait."],
  exits: { "1": { dir: "north", short: "n", name: "Main Street | Mos Eisley" }, "2": { dir: "up", short: "u" } },
} });
assert.equal($("room-name").textContent, "Docking Bay 7");
assert.equal($("room-meta").textContent, "TATOOINE · #100");
assert.deepEqual($("room-desc").children.map(p => p.textContent), ["Sand drifts in.", "Ships wait."]);
const exits = $("room-exits").children;
assert.deepEqual(exits.map(b => b.textContent), ["N · Main Street", "U"], "Lua lists as numbered objects; destination shown");
assert.equal(exits[0].getAttribute("data-dir"), "north");
exits[1].click();
assert.deepEqual(take(), [["move", { dir: "up" }]]);
console.log("PASS: name, meta, description and exits render; an exit posts move");

env.receive({ event: "room", room: { vnum: 0, description: {}, exits: {}, entities: {}, actions: {} } });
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

// ROOM-04: status chips, dark room and the invalid-move jolt.
const chips = () => $("room-status").children.map(c => c.textContent);
env.receive({ event: "room", room: { status: { ship: "Red Fury", following: "Kyle", taxi: true, dark: true },
  effect: { kind: "invalidMove", reason: "Alas, you cannot go that way.", seq: 1 } } });
assert.deepEqual(chips(), ["SHIP Red Fury", "FOLLOW Kyle", "TAXI", "DARK"]);
assert.ok($("room-screen").classList.contains("dark"));
assert.ok($("room-screen").classList.contains("bump-a"));
assert.equal($("room-screen").getAttribute("title"), "Alas, you cannot go that way.");
env.receive({ event: "room", room: { status: { aboard: true },
  effect: { kind: "invalidMove", reason: "Alas, you cannot go that way.", seq: 1 } } });
assert.ok($("room-screen").classList.contains("bump-a"), "the same effect does not replay");
assert.deepEqual(chips(), ["ABOARD"]);
assert.ok(!$("room-screen").classList.contains("dark"));
env.receive({ event: "room", room: { status: {}, effect: { kind: "invalidMove", seq: 2 } } });
assert.ok($("room-screen").classList.contains("bump-b") && !$("room-screen").classList.contains("bump-a"));
assert.equal($("room-screen").getAttribute("title"), "");
assert.deepEqual(chips(), []);
assert.deepEqual(take(), [], "status is display only");
console.log("PASS: status chips, dark room and a jolt per refused move");

// ROOM-02: entity rows open the right-click menu with the sourced commands.
const menus = [];
env.mudforge.showMenu = (items, event) => { menus.push({ items, event }); return true; };
env.receive({ event: "room", room: {
  entities: ["A Bith musician is standing here.", "A crate."],
  actions: [{ id: "look", command: "look", syntax: "look <character>" }, { id: "kill", command: "kill", syntax: "kill <victim>" }],
} });
const rows = $("room-entities").children;
assert.deepEqual(rows.map(r => r.textContent), ["A Bith musician is standing here.", "A crate."]);
const opened = rows[1].dispatch("contextmenu", { clientX: 5, clientY: 6 });
assert.ok(opened.prevented, "the browser menu is replaced");
assert.equal(menus[0].items[0].type + "/" + menus[0].items[0].text, "label/A crate.");
assert.equal(menus[0].items[1].type, "separator");
assert.equal(menus[0].items.slice(2).map(i => i.id).join(), "look:2,kill:2");
assert.equal(menus[0].items[3].text, "kill \u2026  (kill <victim>)");
rows[0].click();
assert.equal(menus[1].items[2].id, "look:1", "a click opens it too (touch)");
env.receive({ event: "room", room: { entities: ["x"] } });
$("room-entities").children[0].click();
assert.equal(menus[2].items.length, 2, "no actions, only the label");
assert.deepEqual(take(), [], "the menu answer comes back as menuselect, not luamsg");
console.log("PASS: entity rows open a menu with the sourced commands");

// pt-BR (I18N-02): the chrome relabels and Lua is asked for the room again.
env.receive({ event: "i18n", lang: "pt-BR", strings: locale.strings("pt-BR") });
assert.deepEqual(take(), [["ready", {}]], "a new language asks Lua to send the room again");
env.receive({ event: "room", room: { status: { ship: "Red Fury", aboard: true, dark: true } } });
assert.equal($("room-name").textContent, "SEM DADOS DA SALA");
assert.deepEqual(chips(), ["NAVE Red Fury", "ESCURO"]);
console.log("PASS: pt-BR chrome and status chips");
