// Holomap page script (HOLOMAP) on top of the UI kit script: a Lua view
// draws rooms, exits and the trail in SVG; rooms walk on click and show their
// name on hover; floor keys pick a floor; the legend fills from Lua.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const LUA = "src/adapters/ui/lotj-holomap.lua";
const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
const env = sandbox(body);
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
widgetScript.run(LUA, env);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);

assert.deepEqual(take(), [["ready", {}]]);
console.log("PASS: the page says ready once");

// A floating window has no native title bar: the casing head drags it.
const head = $("holo-head");
head.dispatch("pointerdown", { screenX: 100, screenY: 100, pointerId: 1 });
head.dispatch("pointermove", { screenX: 112, screenY: 95 });
env.frames.splice(0).forEach(fn => fn());
assert.deepEqual(take(), [["grip", { dx: 12, dy: -5 }]]);
head.dispatch("pointerup");
console.log("PASS: the head grip drags the window");

// Lua lists arrive as numbered objects; optional fields are simply absent.
env.receive({ event: "view", view: {
  area: "Ring of Kafrene", floor: 0, current: 404, width: 120, height: 80,
  floors: { "1": 1, "2": 0, "3": -1 },
  nodes: {
    "1": { num: 404, name: "Central Concourse", sx: 30, sy: 40, up: true },
    "2": { num: 405, name: "Bank Lobby", sx: 60, sy: 50, symbol: "B", color: "#CC79A7", down: true },
    "3": { num: 406, name: "Hall", sx: 90, sy: 60, symbol: "?" },
  },
  links: { "1": { from: 404, to: 405, x1: 30, y1: 40, x2: 60, y2: 50 } },
  trail: { "1": { age: 2, x1: 90, y1: 60, x2: 60, y2: 50 }, "2": { age: 1, x1: 60, y1: 50, x2: 30, y2: 40 } },
} });
assert.equal($("holo-svg").getAttribute("viewBox"), "0 0 120 80");
assert.equal($("holo-meta").textContent, "RING OF KAFRENE · #404");
assert.equal($("holo-links").children.length, 1);
const link = $("holo-links").children[0];
assert.equal([link.getAttribute("x1"), link.getAttribute("y2")].join(), "30,50");
const trail = $("holo-trail").children;
assert.deepEqual(trail.map(t => t.getAttribute("class")), ["trail age-2", "trail age-1"]);
const rooms = $("holo-rooms").children;
assert.equal(rooms.length, 3);
assert.equal(rooms[0].getAttribute("class"), "room here", "the current room is marked");
assert.equal(rooms[1].getAttribute("class"), "room");
const glyphs = g => g.children.filter(c => c.tagName === "TEXT").map(c => c.textContent);
assert.deepEqual(glyphs(rooms[0]), ["▲"], "a way up");
assert.deepEqual(glyphs(rooms[1]), ["B", "▼"], "amenity symbol and a way down");
assert.equal(rooms[1].children.find(c => c.tagName === "TEXT").getAttribute("fill"), "#CC79A7");
assert.equal(rooms[2].children.find(c => c.tagName === "TEXT").getAttribute("fill"), "#6fd8ff", "unknown symbol");
assert.ok(rooms[0].children.some(c => c.getAttribute("class") === "pulse"), "a pulse ring on the current room");
assert.ok($("holo-empty").hidden);
console.log("PASS: rooms, exits, trail, symbols and the current room render");

const floors = $("holo-floors").children;
assert.deepEqual(floors.map(b => b.textContent), ["+1", "0", "-1"]);
assert.equal(floors[1].getAttribute("aria-pressed"), "true");
assert.equal(floors[0].getAttribute("aria-pressed"), "false");
floors[2].click();
assert.deepEqual(take(), [["floor", { z: -1 }]]);
console.log("PASS: floor keys show the floors and pick one");

rooms[1].dispatch("pointerenter", { clientX: 10, clientY: 20 });
const tip = $("holo-tip");
assert.ok(!tip.hidden);
assert.equal(tip.textContent, "Bank Lobby · #405");
assert.equal(tip.style.left + "/" + tip.style.top, "22px/32px");
rooms[1].dispatch("pointermove", { clientX: 30, clientY: 5 });
assert.equal(tip.style.left, "42px");
rooms[1].dispatch("pointerleave");
assert.ok(tip.hidden);
rooms[1].click();
assert.deepEqual(take(), [["walk", { vnum: 405 }]]);
console.log("PASS: hover names a room; a click walks there");

env.receive({ event: "legend", legend: { "1": { symbol: "H", label: "Hotel", color: "#D55E00" } } });
const legend = $("holo-legend").children;
assert.equal(legend.length, 1);
assert.equal(legend[0].children[0].textContent, "H");
assert.equal(legend[0].children[0].style.color, "#D55E00");
assert.equal(legend[0].children[1].textContent, "Hotel");
assert.ok($("holo-legend-btn"), "a LEGEND button, the list shows on hover");
console.log("PASS: the legend lists the amenity symbols");

env.receive({ event: "view", view: { floors: {}, nodes: {}, links: {}, trail: {}, width: 48, height: 48 } });
assert.equal($("holo-meta").textContent, "-");
assert.ok(!$("holo-empty").hidden, "no rooms: say so");
assert.equal($("holo-rooms").children.length, 0);
assert.equal($("holo-floors").children.length, 0);
env.receive({ event: "view" });
env.receive({ event: "view", view: { area: "Ship" } });
assert.equal($("holo-meta").textContent, "SHIP");
env.receive({ event: "theme", vars: {} });
env.receive(null);
env.receive({ event: "other" });
assert.deepEqual(take(), []);
console.log("PASS: an empty view says so; other messages are ignored");
