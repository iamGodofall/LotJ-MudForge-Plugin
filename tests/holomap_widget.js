// Holomap page script (HOLOMAP) on top of the UI kit script: a Lua view
// becomes the 3D map (LotjGfx.holo, recorded here; tests/graphics_widget.js
// covers three.js); rooms walk on click; floor keys pick a floor and move the
// camera there; the legend fills from Lua.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");
const locale = require("./support/locale.js");

const LUA = "src/adapters/ui/lotj-holomap.lua";
const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
const env = locale.install(sandbox(body));
// The real map layout; the 3D view is recorded.
const real = sandbox("<div></div>");
real.window = real;
real.LotjImport = () => new Promise(() => {});
widgetScript.run("src/adapters/ui/lotj-graphics.lua", real);
const gfx = { draws: [], homes: [], stage: null, opts: null, icons: [] };
env.LotjGfx = {
  layout: real.LotjGfx.layout,
  icon(el, symbol, name) { gfx.icons.push([symbol, name]); el.textContent = symbol; },
  holo(stage, opts) {
    gfx.stage = stage; gfx.opts = opts;
    return { draw: l => gfx.draws.push(l), home: (p, gap) => gfx.homes.push([p, gap]) };
  },
};
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
widgetScript.run(LUA, env);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);
const plain = v => JSON.parse(JSON.stringify(v)); // values from the page's realm
const drawn = () => plain(gfx.draws[gfx.draws.length - 1]);
const homed = () => plain(gfx.homes[gfx.homes.length - 1]);

assert.deepEqual(take(), [["ready", {}]]);
assert.equal(gfx.stage, $("holo-view"), "three.js draws in the map view");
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
const view = {
  area: "Ring of Kafrene", floor: 0, current: 404,
  floors: { "1": 1, "2": 0, "3": -1 },
  nodes: {
    "1": { num: 404, name: "Central Concourse", gx: 0, gy: 0, z: 0, up: true },
    "2": { num: 405, name: "Bank Lobby", gx: 1, gy: 0, z: 0, symbol: "B", color: "#CC79A7", down: true },
    "3": { num: 406, name: "Loft", gx: 0, gy: 0, z: 1, symbol: "?" },
  },
  links: { "1": { from: 404, to: 405 }, "2": { from: 404, to: 406, vertical: true } },
  trail: { "1": { age: 1, from: 405, to: 404 } },
};
env.receive({ event: "view", view });
assert.equal($("holo-meta").textContent, "RING OF KAFRENE · #404");
const map = drawn();
assert.deepEqual(map.rooms.map(r => [r.num, r.here, r.far, r.symbol || null]), [[404, true, false, null], [405, false, false, "B"], [406, false, true, "?"]],
  "every room, the current one marked, symbols kept, the other floor dimmed");
assert.equal(map.rooms[1].color, "#CC79A7", "a symbol keeps its legend colour");
assert.equal(map.corridors.length, 1);
assert.equal(map.lifts.length, 1);
assert.deepEqual(map.trail, [{ a: { gx: 1, gy: 0, z: 0 }, b: { gx: 0, gy: 0, z: 0 }, age: 1 }]);
assert.deepEqual(homed(), [{ gx: 0, gy: 0, z: 0 }, 24], "the camera starts on your room");
assert.ok($("holo-empty").hidden);
assert.deepEqual(plain(gfx.opts.colors()),
  { room: "#0E4560", edge: "#6FD8FF", here: "#D4F6FF", hereEdge: "#FFFFFF", line: "#4FB8E8", plate: "#6FD8FF", trail: "#D4F6FF" },
  "no theme tokens (no deck): the hologram's own blues");
console.log("PASS: the view becomes the 3D map: rooms, links, lifts, trail and symbols");

const floors = $("holo-floors").children;
assert.deepEqual(floors.map(b => b.textContent), ["+1", "0", "-1"]);
assert.equal(floors[1].getAttribute("aria-pressed"), "true");
assert.equal(floors[0].getAttribute("aria-pressed"), "false");
floors[2].click();
assert.deepEqual(take(), [["floor", { z: -1 }]]);
const homes = gfx.homes.length;
env.receive({ event: "view", view });
assert.equal(gfx.homes.length, homes, "the same area and floor keep the camera where you left it");
env.receive({ event: "view", view: Object.assign({}, view, { floor: 1 }) });
assert.deepEqual(homed(), [{ gx: 0, gy: 0, z: 1 }, 24], "another floor: the camera goes to it");
env.receive({ event: "view", view: Object.assign({}, view, { floor: 2 }) });
assert.deepEqual(homed(), [{ gx: 0, gy: 0, z: 2 }, 24], "a floor with no rooms yet: its origin");
console.log("PASS: floor keys show the floors, pick one, and the camera follows");

take();
gfx.opts.onWalk(405);
assert.deepEqual(take(), [["walk", { vnum: 405 }]], "a click on a room walks there");
assert.equal($("holo-offline").hidden, true);
gfx.opts.onFail();
assert.equal($("holo-offline").hidden, false, "no three.js (offline): the map says so");
console.log("PASS: a click walks; offline the map says so");

env.receive({ event: "legend", legend: { "1": { symbol: "H", label: "Hotel", color: "#D55E00" } } });
const legend = $("holo-legend").children;
assert.equal(legend.length, 1);
assert.equal(legend[0].children[0].textContent, "H");
assert.deepEqual(gfx.icons, [["H", undefined]], "the place icon (every place the letter means)");
assert.equal(legend[0].children[0].style.color, "#D55E00");
assert.equal(legend[0].children[1].textContent, "Hotel");
assert.ok($("holo-legend-btn"), "a LEGEND button, the list shows on hover");
console.log("PASS: the legend lists the amenity symbols");

env.receive({ event: "view", view: { floors: {}, nodes: {}, links: {}, trail: {} } });
assert.equal($("holo-meta").textContent, "-");
assert.ok(!$("holo-empty").hidden, "no rooms: say so");
assert.equal(drawn().rooms.length, 0);
assert.equal($("holo-floors").children.length, 0);
env.receive({ event: "view" });
env.receive({ event: "view", view: { area: "Ship" } });
assert.equal($("holo-meta").textContent, "SHIP");
env.receive(null);
env.receive({ event: "other" });
assert.deepEqual(take(), []);
console.log("PASS: an empty view says so; other messages are ignored");

// The deck theme's holo tokens colour the map (8-digit hex loses its alpha);
// a theme change redraws the last view in the new colours.
const tokens = { "--map-top": " #3A0A0ACC ", "--map-edge": "#FF5A45", "--map-here": "#FFB22E", "--holo-line": "rgb(1, 2, 3)",
  "--holo-hi": "#FFC2B8", "--holo-trail": "#FFE0DA" };
const styles = [];
env.getComputedStyle = el => { styles.push(el); return { getPropertyValue: name => tokens[name] }; };
assert.deepEqual(plain(gfx.opts.colors()),
  { room: "#3A0A0A", edge: "#FF5A45", here: "#FFB22E", hereEdge: "#FFFFFF", line: "rgb(1, 2, 3)", plate: "#FFC2B8", trail: "#FFE0DA" },
  "the map takes the theme's holo colours");
assert.equal(styles[0], document.documentElement, "read from the page root, where the theme lands");
delete tokens["--holo-trail"];
assert.equal(gfx.opts.colors().trail, "#D4F6FF", "a missing token keeps its blue");
const draws = gfx.draws.length;
env.receive({ event: "theme", vars: { "map-top": "#3A0A0A" } });
assert.equal(gfx.draws.length, draws + 1, "a theme change redraws the map");
assert.deepEqual(plain(gfx.draws[draws]), plain(gfx.draws[draws - 1]), "the same view, in the new colours");
assert.equal(document.documentElement.style.props["--map-top"], "#3A0A0A", "the kit applied the theme first");
assert.deepEqual(take(), []);
delete env.getComputedStyle;
console.log("PASS: the map follows the theme's holo colours and redraws when it changes");

// I18N-02: a new language relabels the window and asks Lua for the legend and map again.
env.receive({ event: "i18n", lang: "pt-BR", strings: locale.strings("pt-BR") });
assert.deepEqual(take(), [["ready", {}]]);
assert.equal($("holo-empty").textContent, "SEM DADOS DO MAPA · ANDE PARA MAPEAR ESTA ÁREA");
env.receive({ event: "view", view: { area: "Bay", floor: 1, floors: [0, 1], current: 1, rooms: [], links: [], trail: [] } });
assert.equal($("holo-floors").children[1].getAttribute("title"), "Andar 1");
console.log("PASS: pt-BR holomap");
