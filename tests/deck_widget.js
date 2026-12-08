// Fixed deck page (FIG-03 full screen): ground and helm screens from the view,
// the own terminal as the RP LOG (time stamps, chat tags that may arrive
// before their line), the command bar modes and history, and every key post.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");
const locale = require("./support/locale.js");

const DECK = "src/adapters/ui/lotj-deck.lua";
const TERM = "src/adapters/ui/lotj-terminal.lua";
const COCKPIT = "src/adapters/ui/lotj-cockpit.lua";
const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(DECK, "utf8"))[1];
const markup = /local MARKUP = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(TERM, "utf8"))[1];

const time = { h: 9, m: 5 };
function FakeDate() { return { getHours: () => time.h, getMinutes: () => time.m }; }

// The graphics (lotj-graphics: three.js, simplex-noise, fitty) are recorded;
// tests/graphics_widget.js covers them. The map layout is the real one.
const real = sandbox("<div></div>");
real.window = real;
real.LotjImport = () => new Promise(() => {});
widgetScript.run("src/adapters/ui/lotj-graphics.lua", real);
function fakeGfx(env) {
  const gfx = env.gfx = { draws: [], homes: [], follows: [], zooms: [], turns: [], wears: 0, fits: 0, stage: null, opts: null, radars: [], radar: null };
  return {
    layout: real.LotjGfx.layout,
    placeLegend(el) { gfx.legend = el; },
    holo(stage, opts) {
      gfx.stage = stage; gfx.opts = opts;
      return { draw: l => gfx.draws.push(l), home: (p, gap) => gfx.homes.push([p, gap]), follow: (p, gap) => gfx.follows.push([p, gap]), zoom: f => gfx.zooms.push(f), turn: a => gfx.turns.push(a) };
    },
    radar(stage, opts) {
      gfx.radar = { stage, opts };
      return { draw: (contacts, range) => gfx.radars.push({ contacts, range }) };
    },
    wear(root) { gfx.wears += root ? 1 : 0; },
    fit(root) { gfx.fits += root ? 1 : 0; },
  };
}

function page(withTerminal, only, withCockpit) {
  // only: one marked part, as lotj-layout parts shows it.
  const part = only ? /<!--part:NAME-->([\s\S]*?)<!--\/part-->/.source.replace("NAME", only) : null;
  const back = /local BACK = '([^']*)'/.exec(fs.readFileSync(DECK, "utf8"))[1];
  const html = only ? '<div id="deck" class="deck part" data-place="ground"><main class="main">' + new RegExp(part).exec(body)[1] + "</main>" + back + "</div>" : body;
  const cockpitMarkup = withCockpit ? /local MARKUP = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(COCKPIT, "utf8"))[1] : "";
  const env = locale.install(sandbox(html.replace("@TERMINAL@", withTerminal ? markup : "").replace("@COCKPIT@", cockpitMarkup)));
  env.Date = function () { return FakeDate(); };
  env.Date.now = () => env.clock;
  // Timers run only when a test calls env.tick() (UI-09's long press).
  env.clock = 10000; env.timers = [];
  env.setTimeout = (fn, ms) => env.timers.push({ fn, ms });
  env.clearTimeout = id => { if (id) env.timers[id - 1] = null; };
  env.tick = () => { const due = env.timers.splice(0); due.forEach(t => { if (t) t.fn(); }); };
  // UI-17: the window's resize and orientationchange (the panels clamp again).
  env.window = { listeners: {}, addEventListener(type, fn) { (this.listeners[type] = this.listeners[type] || []).push(fn); },
    fire(type) { (this.listeners[type] || []).forEach(fn => fn({})); } };
  widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
  if (withTerminal) widgetScript.run(TERM, env);
  if (withCockpit) widgetScript.run(COCKPIT, env);
  env.LotjGfx = fakeGfx(env);
  widgetScript.run(DECK, env);
  return env;
}

const env = page(true);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);
assert.deepEqual(take(), [["term.ready", {}], ["ready", {}]]);
const kids = id => $(id).children;
const plain = v => JSON.parse(JSON.stringify(v)); // values from the page's realm
const drawnMap = () => plain(env.gfx.draws[env.gfx.draws.length - 1]);
const homed = () => plain(env.gfx.homes[env.gfx.homes.length - 1]);
const deep = n => (n.tag === "#text" ? n.text : (n.children.length ? n.children.map(deep).join("") : (n.textContent || "")));
const texts = node => node.children.map(c => c.textContent);

const modes = [{ id: "cmd", label: "CMD", prefix: "" }, { id: "say", label: "SAY", prefix: "say " }];
function view(extra) {
  return Object.assign({
    place: "ground", combat: false, top: { items: [] }, keys: [], helmKeys: [], lookKeys: [], radarKeys: [], stations: [],
    room: false, map: false, places: [], systems: { rows: [], hyper: false, speed: false }, throttle: false,
    contacts: [], target: false,
    enemy: false, look: false, weapon: "laser", weapons: ["laser", "missile", "torpedo"], filters: [], channel: "all",
    modes, dock: [],
  }, extra);
}

// Empty ground screen.
env.receive({ event: "view", view: view() });
assert.equal($("deck").getAttribute("data-place"), "ground");
assert.equal($("deck").classList.contains("combat"), false);
assert.equal($("room-name").textContent, "NO ROOM DATA");
assert.equal(kids("exits")[0].textContent, "—");
assert.equal($("here-label").hidden, true);
assert.equal($("map-title").textContent, "NO MAP DATA");
assert.equal($("map-empty").hidden, false);
assert.equal($("radar-meta").textContent, "no scan yet");
assert.equal($("target-name").textContent, "NO TARGET");
assert.equal($("target-info").textContent, "click a contact to lock it");
assert.equal($("target-status").textContent, "TARGET");
assert.equal($("calc").hidden, true, "no CALCULATE key when it can't be used");
assert.equal($("hyper").hidden, true);
assert.equal($("throttle").hidden, true, "no speed: no throttle");
assert.equal($("calc-state").textContent, "no jump calculated");
assert.equal($("sys-hyper").textContent, "○ not ready");

// Full ground screen.
env.receive({ event: "view", view: view({
  top: { items: [{ label: "HP 1/2", pct: 50, color: "green" }, { label: "MV 1/2", pct: 50 }, { label: "SPD 1" }] },
  keys: [{ id: "search", label: "SEARCH", color: "amber" }, { id: "x", label: "X" }],
  lookKeys: [{ id: "sayto", label: "SAYTO ▸", color: "amber" }],
  room: { name: "Docking Bay 94", area: "MOS EISLEY", description: ["A hangar with", "a ship."], entities: ["Ruhn"],
    exits: [{ dir: "north", label: "N", name: "Corridor", note: "2 people" }, { dir: "up", label: "UP", name: "", note: "" }] },
  map: { area: "Mos Eisley | Tatooine", floor: 0, floors: [0, 1, -1], current: 1, width: 60, height: 40,
    links: [{ from: 1, to: 2 }, { from: 1, to: 77 }], trail: [{ age: 1, from: 2, to: 1 }, { age: 2, from: 1, to: 77 }],
    nodes: [{ num: 1, name: "Bay", gx: 0, gy: 0, up: true }, { num: 2, name: "Hall", gx: 1, gy: 0, down: true }] },
  places: [{ name: "Bay", vnum: 1, rooms: 1, here: true }, { name: "Hall", vnum: 2, rooms: 1 }, { name: "Cantina", vnum: 3, rooms: 4 }],
  filters: [{ id: "all", label: "ALL", color: "amber", active: true }, { id: "tell", label: "TELL·1", color: "blue", channels: ["tell"] }],
  dock: [{ id: "datapad", label: "DP", hint: "datapad", color: "amber" }, { id: "inventory", label: "INV", color: "off" }],
}) });
assert.equal($("helm-title").textContent, "");
assert.equal(kids("top-items").length, 3);
assert.equal(kids("top-items")[0].children[1].children[0].style.width, "50%");
assert.equal(kids("top-items")[2].children.length, 1, "no bar without a level");
assert.equal($("room-name").textContent, "Docking Bay 94");
assert.equal(kids("room-desc").length, 1); assert.equal(kids("room-desc")[0].textContent, "A hangar with a ship.", "the description is one paragraph");
assert.equal($("room-area").textContent, "MOS EISLEY");
assert.equal($("map-nodata").hidden, true, "a room with map data: no note");
assert.equal(deep(kids("room-here")[0]), "☰ Ruhn");
assert.equal($("here-label").hidden, false);
assert.deepEqual(texts(kids("exits")[0]).slice(0, 3), ["N", "Corridor", "2 people"]);
assert.equal(kids("exits")[1].children[1].textContent, "up", "no name: the direction");
assert.equal(kids("actions")[1].className, "dk off", "no colour: an unlit cap");
assert.equal(kids("actions")[0].className, "dk amber");
assert.equal($("map-title").textContent, "MOS EISLEY");
assert.equal($("map-sub").textContent, "DECK 0");
assert.equal(env.gfx.stage, $("map-view"), "three.js draws in the map view");
assert.equal(env.gfx.legend, $("map-places"), "the map legend lists the place icons");
assert.deepEqual(drawnMap(), {
  gap: 24, floors: [{ z: 0, far: false, x1: 0, x2: 1, y1: 0, y2: 0 }],
  corridors: [{ a: { gx: 0, gy: 0, z: 0 }, b: { gx: 1, gy: 0, z: 0 }, far: false }], lifts: [],
  rooms: [{ gx: 0, gy: 0, z: 0, num: 1, name: "Bay", here: true, far: false, up: true, down: false },
    { gx: 1, gy: 0, z: 0, num: 2, name: "Hall", here: false, far: false, up: false, down: true }],
  trail: [{ a: { gx: 1, gy: 0, z: 0 }, b: { gx: 0, gy: 0, z: 0 }, age: 1 }],
}, "a floor, its corridors (a link to a missing room is skipped), the rooms and the trail");
assert.deepEqual(homed(), [{ gx: 0, gy: 0, z: 0 }, 24], "the camera starts on your room");
assert.ok(env.gfx.fits > 0, "key labels are fitted to their keys after each view");
assert.equal($("places-menu").hidden, true, "places wait in a dropdown");
$("map-places").click();
assert.equal($("places-menu").hidden, false);
assert.equal(drawnMap().rooms.length, 2);
assert.equal($("map-empty").hidden, true);
assert.deepEqual(texts($("map-floors")), ["0", "+1", "-1"]);
assert.equal(kids("map-floors")[0].getAttribute("aria-pressed"), "true");
assert.deepEqual(texts(kids("places")[0]), ["▸ Bay", "you"]);
assert.deepEqual(texts(kids("places")[1]), ["Hall", "1 room"]);
assert.deepEqual(texts(kids("places")[2]), ["Cantina", "4 rooms"]);
assert.equal(kids("dock")[1].className, "dk off");
console.log("PASS: the ground screen draws the top bar, room, exits, map, places and dock");

// Ground posts.
take();
kids("exits")[0].click();
kids("exits")[0].children[3].dispatch("click", { stopPropagation() { this.stopped = true; } });
kids("actions")[0].click();
kids("actions")[1].click();
kids("look-keys")[0].click();
env.gfx.opts.onWalk(2);
kids("map-floors")[1].click();
kids("places")[2].click();
kids("filters")[1].click();
kids("dock")[0].click();
$("map-deck").click();
$("map-recenter").click();
assert.deepEqual(take(), [["exit", { dir: "north" }], ["exit", { dir: "north", peek: true }], ["key", { id: "search" }], ["key", { id: "x" }],
  ["key", { id: "sayto" }], ["walk", { vnum: 2 }], ["floor", { z: 1 }], ["walk", { vnum: 3 }], ["channel", { name: "tell" }],
  ["dock", { id: "datapad" }], ["floor", { z: 1 }], ["recenter", {}]]);

// Keys of one colour sit side by side, in the legend's order.
env.receive({ event: "view", view: view({ keys: [{ id: "a", label: "A", color: "red" }, { id: "b", label: "B", color: "amber" },
  { id: "c", label: "C" }, { id: "d", label: "D", color: "blue" }, { id: "e", label: "E", color: "amber" }, { id: "f", label: "F", color: "off" }] }) });
assert.deepEqual(kids("actions").map(k => k.children[0].textContent), ["B", "E", "D", "A", "F", "C"]);
assert.equal(env.document.querySelectorAll(".keys-legend").length, 1, "the top bar explains the key colours");
assert.equal(env.document.querySelectorAll(".sw").length, 5, "one swatch per key colour");
take();
$("deck-off").click();
assert.deepEqual(take(), [["layout", { mode: "off" }]], "◱ MUDFORGE turns the deck off");
// The 3D map: floors stack a third of the widest floor apart; another floor is
// "far"; up/down exits are lifts. + − zoom, ⟲ ⟳ turn, RECENTER homes the camera;
// the drag, the wheel and the click on a room belong to three.js (OrbitControls).
const map3d = { area: "Mos Eisley | Tatooine", floor: 0, floors: [1, 0], current: 1, trail: [],
  links: [{ from: 1, to: 4, vertical: true, far: true }, { from: 4, to: 5 }],
  nodes: [{ num: 1, name: "Bay", gx: 0, gy: 0 }, { num: 4, name: "Loft", gx: 0, gy: 0, z: 1 }, { num: 5, name: "Wing", gx: 12, gy: 3, z: 1 }] };
env.receive({ event: "view", view: view({ map: map3d }) });
const stack = drawnMap();
assert.deepEqual(stack.floors.map(f => [f.z, f.far]), [[0, false], [1, true]], "lower floor first; the other floor is far");
assert.equal(stack.gap, 40, "a floor 12 rooms wide stands 40 units above the next");
assert.deepEqual(stack.lifts, [{ a: { gx: 0, gy: 0, z: 0 }, b: { gx: 0, gy: 0, z: 1 }, far: true }]);
assert.equal(stack.corridors[0].far, true, "a corridor on another floor is far");
assert.equal(stack.rooms[1].far, true);
take();
$("map-zoom-in").click(); $("map-zoom-out").click(); $("map-turn-left").click(); $("map-turn-right").click();
assert.deepEqual(env.gfx.zooms, [0.8, 1.25]);
assert.deepEqual(env.gfx.turns, [-Math.PI / 4, Math.PI / 4]);
const homes = env.gfx.homes.length;
$("map-recenter").click();
assert.equal(env.gfx.homes.length, homes + 1, "RECENTER puts the camera back on your room");
assert.deepEqual(take(), [["recenter", {}]]);
env.receive({ event: "view", view: view({ map: map3d }) });
assert.equal(env.gfx.homes.length, homes + 1, "the same area keeps the camera where you left it");
env.receive({ event: "view", view: view({ map: Object.assign({}, map3d, { area: "Kuat" }) }) });
assert.equal(env.gfx.homes.length, homes + 2, "another area starts on your room again");
env.receive({ event: "view", view: view({ map: Object.assign({}, map3d, { area: "Nar", current: 4 }) }) });
assert.deepEqual(homed()[0], { gx: 0, gy: 0, z: 1 }, "your room on another floor");
env.receive({ event: "view", view: view({ map: Object.assign({}, map3d, { area: "Nal", current: 99 }) }) });
assert.deepEqual(homed()[0], { gx: 0, gy: 0, z: 0 }, "your room not on the map: the area's origin");
// The theme's holo colours reach three.js; 8-digit hex drops its alpha.
const colours = env.gfx.opts.colors();
assert.equal(colours.room, "#0E4560", "no computed style: the default holo blue");
env.getComputedStyle = () => ({ getPropertyValue: name => ({ "--map-top": " #112233AA ", "--holo-line": "rgb(1, 2, 3)" })[name] });
assert.equal(env.gfx.opts.colors().room, "#112233");
assert.equal(env.gfx.opts.colors().line, "rgb(1, 2, 3)");
assert.equal(env.gfx.opts.colors().edge, "#6FD8FF");
delete env.getComputedStyle;
take();
env.gfx.opts.onWalk(5);
assert.deepEqual(take(), [["walk", { vnum: 5 }]], "a click on a room walks there");
assert.equal($("map-offline").hidden, true);
env.gfx.opts.onFail();
assert.equal($("map-offline").hidden, false, "no three.js (offline): the map says so");
console.log("PASS: the 3D map pans, zooms and dims the other floors");

// LOOKING AT: the captured answer, and keys that carry the name.
assert.equal($("look-desc").textContent, "look at someone or something and it stays here");
assert.equal($("look-box").hidden, true, "nothing looked at: no LOOKING AT panel");
env.receive({ event: "view", view: view({ peek: false, room: { name: "Hall", area: "", description: [], entities: [], exits: [{ dir: "north", label: "N", name: "Corridor", note: "" }] } }) });
assert.equal(kids("exits")[0].children.length, 3, "no scan skill: the exits have no PEEK key");
env.receive({ event: "view", view: view({}) });
env.receive({ event: "view", view: view({ look: { name: "Ruhn", lines: [] }, lookKeys: [{ id: "tell", label: "TELL ▸", color: "blue" }] }) });
assert.equal($("look-box").hidden, false, "a look opens the panel");
assert.equal($("look-desc").textContent, "…", "waiting for the answer");
env.receive({ event: "view", view: view({ look: { name: "Ruhn", lines: ["A Rodian with a", "blaster.", "", "", "Excellent condition."] },
  lookKeys: [{ id: "tell", label: "TELL ▸", color: "blue" }] }) });
assert.equal($("look-name").textContent, "Ruhn");
assert.equal($("look-meta").textContent, "look Ruhn");
assert.equal($("look-desc").className, "look-desc has", "no parts: an empty description");
const longText = "A Rodian with a very long description that goes on and on about the jumpsuit, the grease, the tools and the smell of the hangar,";
const more = " and more words to pass the limit of the short text.";
env.receive({ event: "view", view: view({ look: { name: "Ruhn",
  lines: [longText, more, "", "Ruhn is in perfect health.", "<held>  a hydrospanner", "Extra."],
  raws: ["\x1b[33m" + longText + "\x1b[0m", more, "", "x", "y", "z"],
  parts: { desc: [1, 2], condition: 4, worn: [{ slot: "held", item: "a hydrospanner", index: 5 }], rest: [6] } } }) });
assert.ok($("look-desc").className.includes("clamp") && $("look-more").hidden === false && $("look-more").textContent === "MORE ▸");
assert.equal($("look-cond").textContent, "Ruhn is in perfect health.");
assert.ok(deep($("look-desc")).startsWith("A Rodian") && !deep($("look-desc")).includes("[33m"), "colour codes become styles");
assert.deepEqual(texts($("look-worn")), ["held", "a hydrospanner"]);
$("look-more").click();
assert.ok(!$("look-desc").className.includes("clamp") && $("look-more").textContent === "LESS ▴");
assert.deepEqual(texts($("look-worn")), ["held", "a hydrospanner", "Extra."], "MORE also shows the rest");
$("look-more").click();
env.receive({ event: "view", view: view({ look: { name: "Bo", lines: ["A droid."], parts: { desc: [1], worn: [], rest: [] } }, lookKeys: [{ id: "tell", label: "TELL ▸", color: "blue" }] }) });
assert.equal(deep($("look-desc")), "A droid.");
assert.equal($("look-more").hidden, true, "short: no MORE");
take();
kids("look-keys")[0].click();
assert.deepEqual(take(), [["key", { id: "tell", arg: "Bo" }]], "the key carries the name");
env.receive({ event: "view", view: view({ room: { name: "Hall", area: "", description: ["One", "line.", "", "Two."], entities: [], exits: [] } }) });
assert.deepEqual(texts($("room-desc")), ["One line.", "Two."], "a blank line starts a paragraph");
assert.equal($("room-hints").hidden, true, "no hints: no row");
// HUD-05 live 2026-12-03: the top bar is one row; the items past its right
// edge hide behind a "+N" chip that lists them in its tip.
{
  const proto = Object.getPrototypeOf($("top-items"));
  const realRect = proto.getBoundingClientRect;
  $("top-items").rect = { left: 0, right: 250 };
  proto.getBoundingClientRect = function () {
    if (this.rect) return this.rect;
    const at = this.parent ? this.parent.children.indexOf(this) : 0;
    return { left: at * 60, right: at * 60 + 50 };
  };
  const labels = ["HP 1/2", "MV 1/2", "TONE NONE", "OOC 6", "LANG BASIC", "MIND 0"];
  env.receive({ event: "view", view: view({ top: { items: labels.map(label => ({ label })) } }) });
  const shown = kids("top-items").filter(k => k.style.display !== "none");
  assert.deepEqual(shown.map(k => k.className), ["top-item", "top-item", "top-item", "top-item more"]);
  assert.equal(shown[3].textContent, "+3");
  assert.equal(shown[3].title, "OOC 6\nLANG BASIC\nMIND 0");
  $("top-items").rect = { left: 0, right: 400 };
  env.window.fire("resize"); // PERF-01: the same view keeps the bar; a new window size fits it again
  assert.equal(kids("top-items").length, 6, "all fit: no chip");
  proto.getBoundingClientRect = realRect;
  delete $("top-items").rect;
}
// ROOM-07: the commands the room's text suggests are keys under it.
env.receive({ event: "view", view: view({ room: { name: "Academy", area: "", description: ["Type HAIL."], entities: [], exits: [],
  hints: [{ label: "HAIL", command: "hail" }, { label: "HAIL ▸", prefill: "hail " }] } }) });
assert.equal($("room-hints").hidden, false);
assert.equal(kids("room-hints").length, 2);
assert.ok(kids("room-hints")[0].title.length > 0, "a hint key has a tip");
kids("room-hints")[1].click();
assert.deepEqual(take(), [["hint", { index: 2 }]]);
// Helm screen: stations, pilot keys, calculate, systems, radar, target.
env.receive({ event: "view", view: view({
  place: "ship", combat: true, channel: "tell", filters: [{ id: "tell", label: "TELL", color: "blue", channels: ["tell"] }],
  top: { title: "AT HELM", items: [{ label: "● HYPER READY", color: "amber", light: true }] },
  stations: [{ id: "pilot", label: "PILOT", active: true }, { id: "eng", label: "ENG" }, { id: "nav", label: "NAV" }],
  keys: [{ id: "course", label: "COURSE ▸", hint: "x y z", color: "amber", wide: true }],
  helmKeys: [{ id: "calculate" }], throttle: true,
  systems: { rows: [{ label: "HULL", pct: 82, text: "82%", color: "green" }, { label: "SHIELDS", pct: 10, text: "10%", color: "amber" }],
    hyper: true, speed: { value: 120, max: 250 } },
  contacts: [
    { name: "Junker 24", category: "ship", dx: 300, dy: 120, dz: 120, dist: 354, target: true },
    { name: "Kuat Station", category: "station", dx: 600, dy: 0, dz: -40, dist: 612 },
    { name: "Tatooine", category: "planet", dx: -1500, dy: 0, dz: 0, dist: 1500 },
    { name: "Suns", category: "star", dx: 0, dy: 900, dz: 5000, dist: 5000 },
  ],
  target: { status: "sent", name: "Junker 24" }, weapon: "missile",
  radarKeys: [{ id: "radar", label: "RADAR", color: "amber" }, { id: "chaff", label: "CHAFF", color: "amber", active: true }],
}) });
assert.equal($("deck").getAttribute("data-place"), "ship");
assert.equal($("deck").classList.contains("combat"), true);
assert.equal($("helm-title").textContent, "AT HELM");
assert.equal(kids("top-items")[0].className, "top-item light");
assert.equal(kids("stations")[0].className, "dk amber");
assert.equal(kids("stations")[1].className, "dk off");
assert.equal(kids("stations")[2].className, "dk off");
assert.equal(kids("pilot")[0].className, "dk amber wide");
assert.equal(kids("pilot")[0].children[1].textContent, "x y z");
assert.equal($("calc").hidden, false);
assert.equal($("calc-state").textContent, "calculations complete");
assert.equal($("hyper").hidden, false);
const hull = kids("systems")[0], segs = hull.children[1].children;
assert.equal(hull.className, "sys-row");
assert.equal(hull.style.props["--c"], "var(--green)");
assert.equal(segs.length, 20);
assert.equal(segs.filter(seg => seg.className === "on").length, 16, "82% lights 16 of 20 segments");
assert.equal(hull.children[2].textContent, "82%");
assert.equal(kids("systems")[1].className, "sys-row low", "under 25%: the warning band");
assert.equal($("throttle").hidden, false);
assert.equal($("speed").max, "250");
assert.equal($("speed").value, "120");
assert.equal($("speed-v").textContent, "120");
assert.equal($("speed").disabled, false);
assert.equal($("sys-hyper").className, "on");
assert.equal($("radar-meta").textContent, "RNG 5000");
assert.equal($("contacts-title").textContent, "CONTACTS · 4");
assert.equal(env.gfx.radar.stage, $("radar-view"), "three.js draws the radar in its view");
const swept = plain(env.gfx.radars[env.gfx.radars.length - 1]);
assert.equal(swept.range, 5000, "the range reaches the farthest contact");
assert.deepEqual(swept.contacts.map(c => [c.label, c.target, c.world]),
  [["JUNKER 24 +120", true, false], ["KUAT STATION −40", false, true], ["TATOOINE 0", false, true], ["SUNS +5000", false, true]],
  "each contact with its height; target, planets, stars and stations told apart");
assert.deepEqual([swept.contacts[0].dx, swept.contacts[0].dy, swept.contacts[0].dz], [300, 120, 120]);
const radarColours = env.gfx.radar.opts.colors();
assert.deepEqual(plain(radarColours), { ring: "#F0B13A", us: "#F2E6C9", ship: "#F0B13A", world: "#3FB950", target: "#E5484D" }, "the console's colours, or the defaults");
assert.equal($("radar-offline").hidden, true);
env.gfx.radar.opts.onFail();
assert.equal($("radar-offline").hidden, false, "no three.js (offline): the radar says so; CONTACTS still lists them");
assert.deepEqual(texts(kids("contacts")[0]), ["▸ JUNKER 24 TARGET", "354 +120"]);
assert.equal($("target-status").textContent, "TARGET · SENT");
assert.equal($("target-name").textContent, "JUNKER 24");
assert.equal($("target-info").textContent, "354 u · Δz +120");
assert.equal(kids("weapons")[1].className, "weapon on");
assert.equal($("fire-label").textContent, "FIRE MISSILE");
assert.equal($("rp").getAttribute("data-filter"), "tab");
assert.equal($("rp-with").textContent, '.rp-body[data-filter="tab"] .line:not(.ch-tell){display:none}');
assert.equal(kids("radar-keys")[0].className, "rk");
assert.equal(kids("radar-keys")[1].className, "rk active", "NAV-07: the chaff is out, its key is lit");
console.log("PASS: the helm screen draws stations, systems, radar, contacts and the target");

take();
kids("stations")[2].click();
kids("pilot")[0].click();
$("calc").click();
$("hyper").click();
env.gfx.radar.opts.onLock("Kuat Station");
kids("contacts")[0].click();
kids("radar-keys")[0].click();
kids("radar-keys")[1].click();
$("t-lock").click();
$("t-face").click();
$("t-next").click();
kids("weapons")[2].click();
$("t-fire").click();
$("speed").value = "200";
$("speed").dispatch("input");
assert.equal($("speed-v").textContent, "200", "the readout follows the lever");
env.receive({ event: "view", view: view({ place: "ship", throttle: true, systems: { rows: [], hyper: false, speed: { value: 120, max: 250 } } }) });
assert.equal($("speed").value, "200", "a view while dragging does not move the lever");
$("speed").dispatch("change");
assert.deepEqual(take(), [["station", { id: "nav" }], ["key", { id: "course" }], ["key", { id: "calculate" }],
  ["hyperspace", {}], ["lock", { name: "Kuat Station" }], ["lock", { name: "Junker 24" }], ["key", { id: "radar" }], ["key", { id: "chaff" }], ["lock", {}], ["face", {}],
  ["weapon", { name: "torpedo" }], ["weapon", { name: "torpedo" }], ["fire", {}], ["speed", { value: 200 }]]);
env.receive({ event: "view", view: view({ place: "ship", throttle: false, systems: { rows: [], hyper: false, speed: { value: 0, max: 250 } } }) });
assert.equal($("speed").disabled, true, "passenger: the throttle is a readout");
assert.equal($("speed").value, "0");

// A target off the last scan, and no status.
env.receive({ event: "view", view: view({ target: { status: "none", name: "Ghost" }, map: { floors: [0] } }) });
assert.equal($("target-info").textContent, "not on the last scan");
assert.equal($("target-status").textContent, "TARGET");
assert.equal($("map-sub").textContent, "", "no floor: no deck line");
$("map-deck").click();
assert.deepEqual(take(), [], "one floor: DECK does nothing");
env.receive({ event: "view", view: view({ room: { name: "Void", area: "", description: [], entities: [], exits: [] } }) });
assert.equal(kids("exits")[0].textContent, "no obvious exits");

// RP LOG: time stamps, chat tags before and after their line, filters.
time.h = 21; time.m = 2;
env.receive({ event: "term.lines", lines: [{ id: 1, text: "Two troopers march in." }] });
const out = $("lotj-term-out");
assert.equal(out.children[0].getAttribute("data-time"), "21:02");
env.receive({ event: "tag", id: 1, channel: "local", tag: "SAY", sender: "Ruhn", text: "Papers." });
assert.equal(out.children[0].className, "line tag ch-local");
assert.deepEqual(texts(out.children[0]), ["", "SAY", "Ruhn", "Papers."]);
env.receive({ event: "tag", id: 2, channel: "clan", tag: "CLAN", sender: "", text: "crates" });
time.h = 9; time.m = 5;
env.receive({ event: "term.lines", lines: [{ id: 2, text: "[clan] crates" }, { id: 3, text: "plain" }] });
assert.equal(out.children[1].className, "line tag ch-clan");
assert.equal(out.children[1].children[2].textContent, "·", "no sender: a dot");
assert.equal(out.children[2].getAttribute("data-time"), "09:05");
assert.equal(out.children[2].className, "line");
console.log("PASS: the RP LOG stamps lines and tags chat, before or after the line arrives");

{ // Live 2026-12-08: the game wraps a room description at ~78 columns, and each wrapped
  // piece got its own time stamp. In one batch, a line that goes on from a long plain line
  // is its continuation: no stamp. A short line, a command or the next batch starts anew.
  const start = out.children.length;
  env.receive({ event: "term.lines", lines: [
    { id: 40, text: "A wide durasteel corridor stretches north, its walls scored by blaster fire and" },
    { id: 41, text: "patched with mismatched plates." },
    { id: 42, text: "Exits: north south" },
    { id: 43, text: "look", kind: "echo" },
  ] });
  const rows = Array.from(out.children).slice(start);
  assert.equal(rows[0].getAttribute("data-time"), "09:05", "the paragraph's first line has the time");
  assert.ok(rows[1].classList.contains("cont"), "the wrapped piece continues it");
  assert.equal(rows[1].getAttribute("data-time"), null, "no time on the continuation");
  assert.ok(!rows[2].classList.contains("cont"), "after a short line: a new entry");
  assert.ok(!rows[3].classList.contains("cont"), "a command is never a continuation");
  env.receive({ event: "term.lines", lines: [{ id: 44, text: "Another batch." }] });
  assert.ok(!out.children[out.children.length - 1].classList.contains("cont"), "a new batch starts anew");
  console.log("PASS: a wrapped paragraph reads as one RP LOG entry");
}

// Command bar: modes, history, prefill, secret.
env.receive({ event: "view", view: view() });
const input = $("cmd");
input.value = "hello";
$("slot").dispatch("submit");
assert.deepEqual(take().pop(), ["term.command", { text: "hello" }]);
input.dispatch("keydown", { key: "Tab" });
assert.equal($("mode").textContent, "SAY ▾");
input.value = "Then I'll fly her out.";
$("slot").dispatch("submit");
assert.deepEqual(take().pop(), ["term.command", { text: "say Then I'll fly her out." }]);
input.value = "  ";
$("slot").dispatch("submit");
assert.deepEqual(take().pop(), ["term.command", { text: "  " }], "blank: no prefix");
$("mode").click();
assert.equal($("mode").textContent, "CMD ▾");
input.dispatch("keydown", { key: "ArrowUp" });
input.dispatch("keydown", { key: "ArrowUp" });
assert.equal(input.value, "say Then I'll fly her out.");
input.dispatch("keydown", { key: "ArrowDown" });
input.dispatch("keydown", { key: "Enter" });
$("mode").click();
env.receive({ event: "view", view: view({ modes: [modes[0]] }) });
assert.equal($("mode").textContent, "CMD ▾", "a shorter mode list resets the mode");
// DECK-21: a whisper adds TELL <NAME> to the modes, picks it, and its tab
// shows only the tells with that person; a blank line is never sent as a tell.
const tellMode = { id: "tell:arlo", label: "TELL ARLO", prefix: "tell Arlo " };
env.receive({ event: "view", view: view({ modes: modes.concat([tellMode]), channel: "tell:arlo",
  filters: [{ id: "all", label: "ALL", color: "amber" }, { id: "tell:arlo", label: "@ARLO", color: "blue", active: true }] }) });
assert.equal($("rp").getAttribute("data-filter"), "with", "a person's tab");
assert.equal($("rp").getAttribute("data-with"), "arlo");
assert.ok($("rp-with").textContent.includes('[data-with="arlo"]'), "only their lines show");
env.receive({ event: "mode", id: "tell:arlo" });
assert.equal($("mode").textContent, "TELL ARLO ▾");
assert.equal(document.activeElement, input, "ready to type the message");
take();
input.value = "   ";
$("slot").dispatch("submit");
assert.deepEqual(take(), [], "a blank tell is not sent");
input.value = "On my way.";
$("slot").dispatch("submit");
assert.deepEqual(take().pop(), ["term.command", { text: "tell Arlo On my way." }]);
env.receive({ event: "view", view: view({ modes: [tellMode].concat(modes), channel: "all" }) });
assert.equal($("mode").textContent, "TELL ARLO ▾", "the chosen mode holds when the list moves");
assert.equal($("rp").getAttribute("data-filter"), "all");
assert.equal($("rp-with").textContent, "");
env.receive({ event: "mode", id: "gone" });
assert.equal($("mode").textContent, "TELL ARLO ▾", "an unknown mode changes nothing");
// UI-12: a player's tab with SAY and TELL hides every line of neither.
env.receive({ event: "view", view: view({ channel: "t1", filters: [{ id: "all", label: "ALL", color: "amber" },
  { id: "t1", label: "RP", color: "amber", channels: ["local", "tell"], active: true }] }) });
assert.equal($("rp").getAttribute("data-filter"), "tab");
assert.equal($("rp-with").textContent, '.rp-body[data-filter="tab"] .line:not(.ch-local):not(.ch-tell){display:none}');
env.receive({ event: "view", view: view({ channel: "gone" }) });
assert.equal($("rp").getAttribute("data-filter"), "all", "an unknown tab shows everything");
env.receive({ event: "view", view: view({ modes: [tellMode].concat(modes), channel: "all" }) });
env.receive({ event: "term.lines", lines: [{ id: 40, text: "Arlo tells you 'hi'" }] });
env.receive({ event: "tag", id: 40, channel: "tell", tag: "TELL", sender: "Arlo", text: "hi", with: "arlo" });
const told = out.children[out.children.length - 1];
assert.equal(told.getAttribute("data-with"), "arlo", "a tell line says who it is with");
env.receive({ event: "view", view: view() });
// DECK-21 live: TAB away from TELL ARLO while the log shows @ARLO brings
// the log back to ALL (a CMD's answer was hidden); another TELL opens its tab.
const anaMode = { id: "tell:ana", label: "TELL ANA", prefix: "tell Ana " };
const personView = (channel, list) => view({ modes: list, channel });
env.receive({ event: "view", view: personView("tell:arlo", modes.concat([tellMode, anaMode])) });
env.receive({ event: "mode", id: "tell:arlo" });
take();
input.dispatch("keydown", { key: "Tab" });
assert.equal($("mode").textContent, "TELL ANA ▾");
assert.deepEqual(take(), [["channel", { name: "tell:ana" }]], "another TELL: its tab");
env.receive({ event: "view", view: personView("tell:ana", modes.concat([tellMode, anaMode])) });
$("mode").click();
assert.equal($("mode").textContent, "CMD ▾");
assert.deepEqual(take(), [["channel", { name: "all" }]], "out of TELL: the whole log again");
env.receive({ event: "view", view: personView("all", modes.concat([tellMode, anaMode])) });
input.dispatch("keydown", { key: "Tab" });
assert.deepEqual(take(), [], "on ALL, the mode does not move the log");
[1, 2, 3].forEach(() => $("mode").click());
assert.equal($("mode").textContent, "CMD ▾");
console.log("PASS: a whisper picks the TELL <NAME> mode and its tab");
env.receive({ event: "prefill", text: "scan " });
assert.equal(input.value, "scan ");
assert.equal(document.activeElement, input);
env.receive({ event: "term.secret", on: true });
assert.equal(input.type, "password");
env.receive({ event: "term.secret", on: false });
assert.equal(input.type, "text");
env.receive({ event: "focus" });
env.receive({ event: "theme", vars: {} });
env.receive({ event: "other" });
env.receive(null);
console.log("PASS: command bar modes, history, prefill and the password prompt");
// Live 2026-12-03: /cgradient and /lotj-paste lost their echo in the deck bar.
// The page keeps an echo row through the prefill and the game line that follow.
{
  const before = out.children.length;
  env.receive({ event: "term.lines", lines: [{ id: 40, text: "/lotj-paste escape Hello &Rred", kind: "echo" }] });
  env.receive({ event: "prefill", text: "Hello &&Rred" });
  env.receive({ event: "term.lines", lines: [{ id: 41, text: "/cgradient \"Hello there\" #ff0000 #0000ff", kind: "echo" }, { id: 42, text: "[31mHello there[0m" }] });
  const rows = Array.from(out.children).slice(before);
  assert.deepEqual(rows.map((row) => row.className), ["line echo", "line echo", "line"]);
  assert.equal(texts(rows[0]).join(""), "> /lotj-paste escape Hello &Rred");
  assert.equal(texts(rows[1]).join(""), "> /cgradient \"Hello there\" #ff0000 #0000ff");
  console.log("PASS: echo rows stay through a prefill and the game's answer");
}
// Live 2026-12-03 re-test: /lotj-paste's prefill arrives while the bar's own
// submit still runs (MudForge runs the command inside the send), so the bar
// clears its line before it sends and the prefill stays.
{
  const send = env.mudforge.send;
  env.mudforge.send = (event, data) => {
    send(event, data);
    if (event === "term.command") env.receive({ event: "prefill", text: "Hello &&Rred" });
  };
  $("cmd").value = "/lotj-paste escape Hello &Rred";
  $("slot").dispatch("submit");
  env.mudforge.send = send;
  assert.equal($("cmd").value, "Hello &&Rred", "the prefill outlives the submit");
  assert.deepEqual(take().pop(), ["term.command", { text: "/lotj-paste escape Hello &Rred" }]);
  console.log("PASS: a prefill made while the bar submits stays in the bar");
}
// DECK-29: a sent command takes its outcome's colour; the hover names it and
// shows the game's answer (or that there was none), in the player's language.
{
  env.receive({ event: "term.lines", lines: [
    { id: 50, text: "tell bob hi", kind: "echo", outcome: "fail", answer: "They aren't here." },
    { id: 51, text: "save", kind: "echo" },
    { id: 52, text: "plain" },
  ] });
  const row = id => Array.from(out.children).find(r => r.getAttribute("data-id") === String(id));
  assert.ok(row(50).classList.contains("out-fail"));
  assert.equal(row(50).getAttribute("title"), "Failed: the game refused it\nThe game answered:\nThey aren't here.");
  env.receive({ event: "term.outcome", id: 51, outcome: "ok", answer: "" });
  assert.equal(row(51).getAttribute("title"), "Worked\nThe game answered nothing.");
  row(52).setAttribute("data-answer", "");
  // live 2026-12-03: a tip already shown moved row 50's title to data-tip
  row(50).setAttribute("data-tip", row(50).getAttribute("title"));
  row(50).removeAttribute("title");
  env.receive({ event: "i18n", lang: "pt-BR", strings: locale.strings("pt-BR") });
  assert.equal(row(51).getAttribute("title"), "Funcionou\nO jogo não respondeu nada.", "a language change relabels the hover");
  assert.equal(row(50).getAttribute("data-tip"), "Falhou: o jogo recusou\nO jogo respondeu:\nThey aren't here.",
    "and a tip already shown");
  assert.equal(row(52).getAttribute("title"), null, "a row with no outcome gets no hover");
  env.receive({ event: "i18n", lang: "en", strings: locale.strings("en") });
  console.log("PASS: sent commands are coloured by outcome with the answer as hover");
}
// COMMS-05: a tip pops up over the RP LOG and closes by itself or on a click.
{
  const timers = [];
  env.setTimeout = (fn, ms) => timers.push({ fn, ms });
  const rp = $("rp");
  const stack = () => rp.children.find(c => c.classList.contains("tip-stack"));
  env.receive({ event: "tip", id: 70, text: "Use HELP NEWBIE." });
  const pop = stack().children[0];
  assert.equal(pop.getAttribute("role"), "status");
  assert.deepEqual(pop.children.map(c => c.textContent), ["TIP", "Use HELP NEWBIE."]);
  assert.match(pop.getAttribute("title"), /closes by itself/);
  assert.equal(timers[0].ms, 6000);
  timers.shift().fn();
  assert.ok(pop.classList.contains("out"), "it fades out on its own");
  timers.shift().fn();
  assert.equal(stack().children.length, 0, "then leaves");
  for (const n of [1, 2, 3, 4]) env.receive({ event: "tip", text: "tip " + n });
  assert.deepEqual(stack().children.map(p => p.children[1].textContent), ["tip 2", "tip 3", "tip 4"], "three at most, oldest first out");
  stack().children[0].click();
  assert.ok(stack().children[0].classList.contains("out"), "a click closes it");
  timers.length = 0;
  delete env.setTimeout;
  stack().children[1].click();
  assert.equal(stack().children.length, 2, "no timers: it goes at once");
  const closed = stack().children[0];
  closed.remove();
  env.setTimeout = (fn, ms) => timers.push({ fn, ms });
  env.receive({ event: "tip", text: "late" });
  delete env.setTimeout;
  timers.filter(x => x.ms === 6000).forEach(x => x.fn());
  env.receive({ event: "tip", text: "" });
  env.receive({ event: "tip" });
  assert.equal(stack().children.length, 1, "no text: no popup; a closed tip's timer does nothing");
  stack().children[0].remove();
  console.log("PASS: game tips pop up over the RP LOG and close by themselves");
}

// Without the terminal component (a host that mounts it elsewhere).
const bare = page(false);
const b = id => bare.document.getElementById(id);
assert.deepEqual(bare.posted.splice(0), [["ready", {}]]);
b("t-next").click();
b("map-deck").click();
assert.deepEqual(bare.posted.splice(0), [], "no view yet: nothing to cycle");
bare.receive({ event: "tag", id: 1, channel: "local", tag: "SAY", sender: "a", text: "b" });
b("cmd").value = "look";
b("slot").dispatch("submit");
b("cmd").dispatch("keydown", { key: "ArrowUp" });
assert.equal(b("cmd").value, "look", "no terminal: the bar's own history");
bare.receive({ event: "view", view: view({ map: { floors: [0, 1], floor: 1 } }) });
b("map-deck").click();
assert.deepEqual(bare.posted.splice(0), [["command", { text: "look" }], ["floor", { z: 0 }]]);
console.log("PASS: the page works without the terminal component");

// A part on its own: the command bar without the terminal sends the command
// to Lua and keeps its own history; the left part renders with nothing else.
const command = page(false, "command");
const c = id => command.document.getElementById(id);
command.posted.splice(0);
command.receive({ event: "view", view: view({ modes }) });
c("cmd").value = "look";
c("slot").dispatch("submit");
c("cmd").dispatch("keydown", { key: "Tab" });
c("cmd").value = "hello";
c("slot").dispatch("submit");
c("cmd").value = " ";
c("slot").dispatch("submit");
assert.deepEqual(command.posted.splice(0), [["command", { text: "look" }], ["command", { text: "say hello" }], ["command", { text: " " }]]);
c("cmd").dispatch("keydown", { key: "ArrowUp" });
assert.equal(c("cmd").value, "say hello");
c("cmd").dispatch("keydown", { key: "ArrowUp" });
c("cmd").dispatch("keydown", { key: "ArrowUp" });
assert.equal(c("cmd").value, "look", "stops at the oldest");
c("cmd").dispatch("keydown", { key: "ArrowDown" });
c("cmd").dispatch("keydown", { key: "ArrowDown" });
assert.equal(c("cmd").value, "", "past the newest: empty");
const left = page(false, "left");
left.receive({ event: "view", view: view({ place: "ship", combat: true }) });
assert.equal(left.document.getElementById("deck").getAttribute("data-place"), "ship");
assert.equal(left.document.getElementById("map-title"), null, "the map is another part");
const top = page(false, "top");
top.posted.splice(0);
top.document.getElementById("back-full").click();
assert.deepEqual(top.posted.splice(0), [["layout", { mode: "full" }]], "FULL DECK asks for the full deck");
console.log("PASS: a part works on its own page (command bar without the terminal, left panel)");

// Deck theme: the tokens on the root, the label, and a picker that asks Lua.
take();
env.receive({ event: "deckTheme", id: "jedi", label: "JEDI ORDER", hw: "temple", vars: { amber: "#C8763E", "case": "#1D1610" },
  list: [{ id: "neutral", label: "NEUTRAL" }, { id: "jedi", label: "JEDI ORDER", lore: "Jedi Temple: sandstone.", swatch: ["#111", "#222", "#333"], suggested: true }] });
assert.ok(kids("theme-menu")[1].className.includes("suggested") && deep(kids("theme-menu")[1]).includes("★ JEDI ORDER"), "the clan's console is starred");
assert.ok(deep(kids("theme-menu")[1]).includes("Jedi Temple") && kids("theme-menu")[1].children[0].children.length === 3, "each console shows its lore and a swatch");
assert.equal($("theme-btn").textContent, "THEME JEDI ORDER · ⚙");
assert.equal(env.document.documentElement.style.props["--amber"], "#C8763E");
assert.equal(env.document.documentElement.getAttribute("data-hw"), "temple", "the console hardware changes too");
assert.equal($("theme-menu").hidden, true);
$("theme-btn").click();
assert.equal($("theme-menu").hidden, false, "the button opens the list");
assert.equal(kids("theme-menu")[1].getAttribute("aria-pressed"), "true", "the current theme is marked");
kids("theme-menu")[0].click();
assert.equal($("theme-menu").hidden, true);
assert.deepEqual(take(), [["theme", { id: "neutral" }]]);
$("theme-btn").click();
$("theme-btn").click();
assert.equal($("theme-menu").hidden, true, "the button closes the list too");
$("theme-btn").click();
env.document.dispatch("keydown", { key: "Enter" });
env.document.dispatch("click", { target: kids("theme-menu")[0].children[0] });
env.document.dispatch("click", { target: $("theme-btn") });
assert.equal($("theme-menu").hidden, false, "other keys and clicks inside the menu or on its button leave it open");
env.document.dispatch("keydown", { key: "Escape" });
assert.equal($("theme-menu").hidden, true, "Escape closes the list");
$("theme-btn").click();
env.document.dispatch("click", { target: $("deck") });
assert.equal($("theme-menu").hidden, true, "a click outside closes the list");
// In MudForge the deck's own handlers stop clicks and the client pulls focus
// away: the menu listens in the capture phase, takes focus when it opens, and
// carries its own CLOSE key.
assert.ok(["pointerdown", "click", "keydown"].every(t => env.document.captured.includes(t)), "dismissal listens in the capture phase");
$("theme-btn").click();
assert.ok(env.document.activeElement === kids("theme-menu")[1], "the open menu puts the keyboard on the current console");
assert.equal($("theme-btn").getAttribute("aria-expanded"), "true");
assert.equal($("theme-menu").getAttribute("tabindex"), "-1");
env.document.dispatch("pointerdown", { target: kids("theme-menu")[0] });
assert.equal($("theme-menu").hidden, false, "a press inside the menu leaves it open");
env.document.dispatch("pointerdown", { target: $("deck") });
assert.equal($("theme-menu").hidden, true, "a press outside closes it before any handler can stop the click");
$("theme-btn").click();
env.document.dispatch("pointerdown", { target: env.document });
assert.equal($("theme-menu").hidden, true, "a press on the page itself (no element) closes it too");
$("theme-btn").click();
const close = kids("theme-menu")[kids("theme-menu").length - 1];
assert.ok(close.className.includes("close") && deep(close).includes("✕ CLOSE"), "the menu ends with a CLOSE key");
take();
close.click();
assert.equal($("theme-menu").hidden, true, "CLOSE closes the list");
assert.deepEqual(take(), [], "and picks no console");
env.receive({ event: "deckTheme" });
assert.equal($("theme-btn").textContent, "THEME NEUTRAL · ⚙", "an empty message falls back to neutral");
assert.equal(env.document.documentElement.getAttribute("data-hw"), "freighter");
assert.ok(env.gfx.wears > 1, "panels and keys get their wear after each view and theme change");
assert.ok(env.gfx.draws.length > 0, "a theme change redraws the map in its colours");
assert.ok(env.gfx.radars.length > 1, "and the radar");
console.log("PASS: the theme picker recolours the deck and asks for a theme");

// CHARACTER panel: tabs, rows with keys, stats cells, who sections, loading and empty states.
take();
const tabs = [{ id: "inventory", label: "INVENTORY" }, { id: "equipment", label: "EQUIPMENT" }, { id: "stats", label: "STATS" }, { id: "who", label: "WHO" }];
const charView = extra => view({ character: Object.assign({ open: true, tab: "inventory", tabs, loading: false,
  inventory: false, equipment: false, stats: false, who: false }, extra) });
env.receive({ event: "view", view: view({ character: false }) });
assert.equal($("char").hidden, true, "no panel until INV");
env.receive({ event: "view", view: charView({ loading: "inventory" }) });
assert.equal($("char").hidden, false);
assert.equal(deep($("char-body")).includes("reading"), true);
env.receive({ event: "view", view: charView({}) });
assert.ok(deep($("char-body")).includes("press REFRESH"));
env.receive({ event: "view", view: charView({ inventory: [] }) });
assert.ok(deep($("char-body")).includes("you carry nothing"));
env.receive({ event: "view", view: charView({ inventory: [{ name: "A portable datapad", key: "datapad", count: 1 }, { name: "A flashlight", key: "flashlight", count: 2 }] }) });
assert.equal(kids("char-body").length, 2);
assert.ok(deep(kids("char-body")[1]).includes("×2"));
kids("char-body")[0].children[2].children[0].click();
kids("char-body")[0].children[2].children[2].click();
kids("char-tabs")[2].click();
$("char-refresh").click();
$("char-close").click();
assert.deepEqual(take(), [["char", { op: "act", a: "look", b: "datapad" }], ["char", { op: "act", a: "drop", b: "datapad" }],
  ["char", { op: "tab", a: "stats" }], ["char", { op: "refresh" }], ["char", { op: "close" }]]);
env.receive({ event: "view", view: charView({ inventory: [{ name: "A datapad", key: "datapad", count: 1 }], equipment: [{ slot: "worn on head", name: "A helmet", condition: "", key: "helmet" }] }) });
assert.equal(kids("char-body").length, 3, "carried, then WORN and the worn items");
assert.ok(deep(kids("char-body")[1]).includes("WORN") && deep(kids("char-body")[2]).includes("worn on head"));
kids("char-body")[2].children[2].children[1].click();
assert.deepEqual(take(), [["char", { op: "act", a: "remove", b: "helmet" }]]);
env.receive({ event: "view", view: charView({ tab: "equipment", equipment: [] }) });
assert.ok(deep($("char-body")).includes("you wear nothing"));
env.receive({ event: "view", view: charView({ tab: "equipment", equipment: [{ slot: "worn on head", name: "A helmet", condition: "superb", key: "helmet" },
  { slot: "held", name: "A torch", condition: "", key: "torch" }] }) });
assert.ok(deep(kids("char-body")[0]).includes("worn on head") && deep(kids("char-body")[0]).includes("(superb)"));
assert.equal(kids("char-tabs")[1].className.includes("active"), true, "the shown tab is marked");
env.receive({ event: "view", view: charView({ tab: "stats", stats: { name: "Testchar the Hutt", hp: 1600, maxHp: 1600, move: 1000, maxMove: 1000,
  weight: 14, maxWeight: 600, credits: 100000, stats: [{ name: "STR", value: "21" }], classes: [{ name: "combat", level: "1", max: "---" }] } }) });
assert.ok(deep($("char-body")).includes("Testchar the Hutt") && deep($("char-body")).includes("1600 / 1600"));
assert.ok(deep($("char-body")).includes("COMBAT") && deep($("char-body")).includes("—"), "a missing value shows a dash");
env.receive({ event: "view", view: charView({ tab: "stats", stats: {} }) });
env.receive({ event: "view", view: charView({ tab: "who", who: { sections: [{ title: "Immortal Staff",
  people: [{ text: "[Co-Owner] Arlo Q'Vin", name: "Arlo" }, { text: "GTA6 thread" }] }], notes: ["66 players online."] } }) });
assert.ok(deep($("char-body")).includes("IMMORTAL STAFF") && deep($("char-body")).includes("66 players online."));
const arlo = kids("char-body")[1].children[2].children;
assert.deepEqual([arlo.length, deep(arlo[0]), deep(arlo[1])], [2, "TELL ▸", "LOOK"], "DECK-21: a named player gets TELL ▸ and LOOK");
assert.equal(kids("char-body")[2].children[2].children.length, 0, "a line with no name gets no keys");
arlo[0].click();
arlo[1].click();
assert.deepEqual(take(), [["char", { op: "act", a: "tell", b: "Arlo" }], ["char", { op: "act", a: "look", b: "Arlo" }]]);
env.receive({ event: "view", view: charView({ tab: "who", who: {} }) });
console.log("PASS: the CHARACTER panel draws every tab and sends its keys");

// UI-10: each item row, stat and attribute draws its kind icon in its colour group; who lines a person.
const icoOf = node => node.children.find(c => (c.className || "").split(" ").includes("ico"));
env.receive({ event: "view", view: charView({ inventory: [{ name: "a DL-44 heavy blaster pistol", key: "pistol", count: 1, kind: "blaster", group: "arms" },
  { name: "A thing", key: "thing", count: 1 }], equipment: [{ slot: "worn on head", name: "A helmet", condition: "", key: "helmet", kind: "head", group: "wear" }] }) });
const gun = kids("char-body")[0];
assert.ok(gun.className.includes("has-ico") && gun.className.includes("kind-arms"), "the row carries its colour group");
assert.equal(gun.children[0].className, "ico kind-arms", "the icon leads the row");
assert.equal(gun.children[2].children.length, 3, "the keys stay last");
assert.equal(kids("char-body")[1].children[0].className, "ico kind-misc", "an item with no kind gets the plain box");
assert.equal(kids("char-body")[3].children[0].className, "ico kind-wear");
env.receive({ event: "view", view: charView({ tab: "stats", icons: { hp: ["hp", "arms"], credits: ["credits", "value"] },
  stats: { name: "Testchar", hp: 10, maxHp: 10, credits: 5, stats: [{ name: "STR", value: "21", icon: "str", group: "arms" }, { name: "XYZ", value: "1" }] } }) });
const cells = kids("char-body")[0].children;
assert.equal(icoOf(cells[3].children[0]).className, "ico kind-arms", "HP has its icon in the label");
assert.equal(icoOf(cells[0].children[0]), undefined, "a field with no icon stays bare");
const attrs = kids("char-body")[2].children;
assert.equal(icoOf(attrs[0].children[0]).className, "ico kind-arms");
assert.equal(icoOf(attrs[1].children[0]), undefined);
env.receive({ event: "view", view: charView({ tab: "who", who: { sections: [{ title: "Players", people: [{ text: "Arlo", name: "Arlo" }] }] } }) });
assert.equal(kids("char-body")[1].children[0].className, "ico kind-misc", "a who line draws a person");
console.log("PASS: CHARACTER rows and cells draw their kind icons (UI-10)");

// AUTO: bot loops and switches, each with a tooltip.
const autoView = extra => view({ automation: Object.assign({ open: true, bot: { running: false, status: "idle" },
  loops: [{ id: "research", label: "RESEARCH", tip: "Researches skills under 90%" }, { id: "study", label: "STUDY ▸", tip: "Studies" }],
  setup: [{ id: "prompt", label: "DECK PROMPT ▸", tip: "Sets the prompt" }],
  settings: [{ key: "automap", name: "AUTOMAP", tip: "Draw new rooms", on: true }, { key: "session_log", name: "SESSION LOG", tip: "Log", on: false }] }, extra) });
env.receive({ event: "view", view: view({ automation: false }) });
assert.equal($("auto").hidden, true, "no panel until AUTO");
env.receive({ event: "view", view: autoView({}) });
assert.equal($("auto").hidden, false);
assert.ok(deep($("auto-status")).includes("idle"));
assert.equal(kids("auto-loops")[0].title, "Researches skills under 90%", "a tooltip on every key");

kids("auto-loops")[0].click();
assert.ok(kids("auto-settings")[0].className.includes("active") && !kids("auto-settings")[1].className.includes("active"), "a switch shows on/off");
assert.ok(deep(kids("auto-settings")[0]).includes("ON") && deep(kids("auto-settings")[1]).includes("OFF"));
kids("auto-settings")[1].click();
$("auto-stop").click();
$("auto-continue").click();
$("auto-close").click();
assert.deepEqual(take(), [["auto", { op: "loop", a: "research" }], ["auto", { op: "toggle", a: "session_log" }],
  ["auto", { op: "stop" }], ["auto", { op: "continue" }], ["auto", { op: "close" }]]);
kids("auto-setup")[0].click();
assert.deepEqual(take(), [["auto", { op: "setup", a: "prompt" }]]);
assert.equal(kids("auto-setup")[0].title, "Sets the prompt");
env.receive({ event: "view", view: autoView({ bot: { running: true, status: "ponder: ponder" } }) });
assert.ok(deep($("auto-status")).includes("ponder: ponder") && $("auto-status").className.includes("on"));
// The panels float: drag the head to move them; a key on the head does not drag.
const deckBody = $("auto").document.body;
$("auto-head").dispatch("pointerdown", { clientX: 100, clientY: 100, target: $("auto-close") });
deckBody.dispatch("pointermove", { clientX: 150, clientY: 140 });
assert.equal($("auto").style.left, undefined, "pressing a key does not drag");
$("auto-head").dispatch("pointerdown", { clientX: 100, clientY: 100, target: $("auto-head") });
deckBody.dispatch("pointermove", { clientX: 150, clientY: 140 });
assert.equal($("auto").style.left, "50px");
assert.equal($("auto").style.top, "40px");
deckBody.dispatch("pointerup", {});

// UI-17: pointer events (a finger drags too), clamped to every window edge, and
// clamped again when the window resizes or the tablet turns.
{
  const auto = $("auto"), head = $("auto-head");
  env.innerWidth = 800; env.innerHeight = 600;
  Object.assign(auto, { offsetWidth: 300, offsetHeight: 200, offsetLeft: 50, offsetTop: 40 });
  const captured = [];
  head.setPointerCapture = id => captured.push(id);
  head.dispatch("pointerdown", { clientX: 100, clientY: 100, pointerId: 7, pointerType: "touch", target: head });
  assert.deepEqual(captured, [7], "the head keeps the finger while it drags");
  deckBody.dispatch("pointermove", { clientX: 2000, clientY: 2000 });
  assert.equal(auto.style.left, "500px", "never past the right edge");
  assert.equal(auto.style.top, "400px", "never past the bottom edge");
  deckBody.dispatch("pointermove", { clientX: -500, clientY: -500 });
  assert.equal(auto.style.left, "0px");
  assert.equal(auto.style.top, "0px");
  deckBody.dispatch("pointerup", {});
  deckBody.dispatch("pointermove", { clientX: 300, clientY: 300 });
  assert.equal(auto.style.left, "0px", "a lifted finger drags nothing");
  Object.assign(auto, { offsetLeft: 0, offsetTop: 0 });
  head.dispatch("pointerdown", { clientX: 0, clientY: 0, pointerId: 8, target: head });
  deckBody.dispatch("pointermove", { clientX: 450, clientY: 350 });
  deckBody.dispatch("pointercancel", {});
  assert.equal(auto.style.left, "450px");
  // The tablet turns: the panel that was in view stays in view.
  Object.assign(auto, { offsetLeft: 450, offsetTop: 350 });
  env.innerWidth = 600; env.innerHeight = 500;
  env.window.fire("orientationchange");
  assert.equal(auto.style.left, "300px");
  assert.equal(auto.style.top, "300px");
  env.innerWidth = 400; env.innerHeight = 300;
  env.window.fire("resize");
  assert.equal(auto.style.left, "100px");
  assert.equal(auto.style.top, "100px");
  // A panel never moved keeps its stylesheet place.
  assert.equal($("hail").style.left, undefined, "an untouched panel keeps its CSS place");
  head.dispatch("pointerdown", { clientX: 0, clientY: 0, target: $("auto-close") });
  deckBody.dispatch("pointermove", { clientX: 30, clientY: 30 });
  assert.equal(auto.style.left, "100px", "a key on the head does not drag");
  console.log("PASS: CHARACTER/AUTO/HAIL drag by pointer, clamp to the window and again on resize or rotation");
}

// HAIL (ROOM-06): the destinations in their own window; a click hails there.
env.receive({ event: "view", view: view({ hail: false }) });
assert.equal($("hail").hidden, true, "no HAIL window until a hail");
env.receive({ event: "view", view: view({ hail: { open: true, loading: true, places: [], notes: [] } }) });
assert.equal($("hail").hidden, false);
assert.ok(deep($("hail-status")).includes("reading"));
env.receive({ event: "view", view: view({ hail: { open: true, loading: false, notes: ["A ride costs 20 credits."],
  places: [{ name: "Library", go: "library", note: "for RESEARCH" }, { name: "Coronet Hospital", go: "coronet hospital" }] } }) });
assert.equal(deep($("hail-status")), "");
assert.equal(kids("hail-places").length, 2);
assert.equal($("hail-pick").hidden, false, "places: the pick line shows");
assert.equal(kids("hail-places")[1].title, "hail coronet hospital", "the tip shows the command");
assert.ok(deep(kids("hail-places")[0]).includes("for RESEARCH"));
assert.ok(deep($("hail-notes")).includes("20 credits"));
kids("hail-places")[1].click();
$("hail-refresh").click();
$("hail-close").click();
assert.deepEqual(take(), [["hail", { op: "go", a: 2 }], ["hail", { op: "open" }], ["hail", { op: "close" }]]);
env.receive({ event: "view", view: view({ hail: { open: true, loading: false, places: [] } }) });
assert.ok(deep($("hail-status")).includes("No destinations"));
assert.equal($("hail-pick").hidden, true, "no places: only the empty note");
assert.equal(kids("hail-notes").length, 0);
console.log("PASS: the HAIL window lists destinations, notes and its keys");
$("auto-head").dispatch("pointerdown", { clientX: 100, clientY: 100, target: $("auto-head") });
deckBody.dispatch("pointermove", { clientX: -900, clientY: 0 });
assert.equal($("auto").style.left, "0px", "never off the left edge");
deckBody.dispatch("pointerup");
deckBody.dispatch("pointermove", { clientX: 300, clientY: 300 });
assert.equal($("auto").style.left, "0px", "released: no drag");
$("char-head").dispatch("pointerdown", { clientX: 1, clientY: 1, target: {} });
deckBody.dispatch("pointerup");
console.log("PASS: the AUTO panel draws loops and switches with tooltips and sends its keys");

// UI-01 · the narrow deck: one pane at a time, chosen on a tab bar (scripts/ui/cards/mobile_se.py).
{
  const w = page(true);
  const $w = id => w.document.getElementById(id);
  const tabs = () => $w("panes").children;
  w.posted.splice(0);
  w.receive({ event: "view", view: view() });
  assert.equal($w("deck").getAttribute("data-pane"), "center", "an old view: the RP LOG");
  assert.equal(tabs().length, 0);
  assert.equal($w("panes").getAttribute("role"), "tablist");
  const panes = [{ id: "left", label: "ROOM" }, { id: "center", label: "RP LOG", active: true }, { id: "right", label: "MAP" }];
  w.receive({ event: "view", view: view({ pane: "center", panes }) });
  assert.deepEqual(tabs().map(t => deep(t)), ["ROOM", "RP LOG", "MAP"]);
  assert.deepEqual(tabs().map(t => t.getAttribute("role")), ["tab", "tab", "tab"]);
  assert.deepEqual(tabs().map(t => t.getAttribute("aria-selected")), ["false", "true", "false"]);
  assert.ok(tabs()[1].className.includes("amber") && tabs()[0].className.includes("off"), "the lit tab is the shown pane");
  tabs()[0].click();
  assert.equal($w("deck").getAttribute("data-pane"), "left", "the pane changes at once");
  assert.deepEqual(w.posted.splice(0), [["pane", { id: "left" }]], "and Lua saves it");
  console.log("PASS: the narrow deck's tab bar shows one pane and asks Lua to keep the choice");

  // UI-18: on a phone the dock and the skills sit in a drawer; the ... key opens and closes it.
  const keys = $w("keys-btn");
  assert.equal(keys.getAttribute("aria-expanded"), "false");
  keys.click();
  assert.ok($w("deck").classList.contains("keys-open"), "the drawer opens");
  assert.equal(keys.getAttribute("aria-expanded"), "true");
  keys.click();
  assert.ok(!$w("deck").classList.contains("keys-open"), "and closes");
  assert.equal(keys.getAttribute("aria-expanded"), "false");
  assert.deepEqual(w.posted.splice(0), [], "the drawer is the page's own: nothing goes to Lua");
  console.log("PASS: UI-18 the keys drawer opens and closes");

  // UI-01 · keyboard: Tab reaches every key (buttons, and exit rows with tabindex);
  // Enter and Space press an exit row; arrows move inside a key grid.
  w.receive({ event: "view", view: view({ pane: "center", panes,
    keys: [{ id: "a", label: "A" }, { id: "b", label: "B" }, { id: "c", label: "C" }, { id: "d", label: "D" }],
    room: { name: "Bay", area: "", description: [], entities: [], exits: [{ dir: "north", label: "N", name: "Hall", note: "" }] },
    dock: [{ id: "datapad", label: "DP" }, { id: "comms", label: "CM" }] }) });
  const row = $w("exits").children[0];
  assert.equal(row.getAttribute("tabindex"), "0", "an exit row is reachable by Tab");
  w.posted.splice(0);
  w.document.dispatch("keydown", { key: "Enter", target: row, preventDefault() {} });
  w.document.dispatch("keydown", { key: " ", target: row, preventDefault() {} });
  assert.deepEqual(w.posted.splice(0), [["exit", { dir: "north" }], ["exit", { dir: "north" }]], "Enter and Space press it");
  w.document.dispatch("keydown", { key: "Enter", target: $w("actions").children[0] });
  assert.deepEqual(w.posted.splice(0), [], "a real button presses itself: no second press");
  w.document.dispatch("keydown", { key: "x", target: row });
  w.document.dispatch("keydown", { key: "Enter" });
  assert.deepEqual(w.posted.splice(0), []);
  // A 2 x 2 grid of keys: arrows move by where the keys are drawn.
  const grid = $w("actions").children;
  grid.forEach((k, i) => { k.getBoundingClientRect = () => ({ left: (i % 2) * 60, top: Math.floor(i / 2) * 40, width: 50, height: 30 }); });
  let prevented = 0;
  const press = (key, target) => w.document.dispatch("keydown", { key, target, preventDefault() { prevented++; } });
  press("ArrowRight", grid[0]);
  assert.ok(w.document.activeElement === grid[1], "right: the key beside it");
  press("ArrowDown", grid[1]);
  assert.ok(w.document.activeElement === grid[3], "down: the key under it");
  press("ArrowLeft", grid[3]);
  assert.ok(w.document.activeElement === grid[2]);
  press("ArrowUp", grid[2]);
  assert.ok(w.document.activeElement === grid[0]);
  press("ArrowRight", grid[1]);
  assert.ok(w.document.activeElement === grid[2], "right at a row's end: the next row");
  press("ArrowLeft", grid[2]);
  assert.ok(w.document.activeElement === grid[1], "left at a row's start: the row before");
  press("ArrowUp", grid[0]);
  press("ArrowLeft", grid[0]);
  assert.ok(w.document.activeElement === grid[1], "nothing above or before the first key: the focus stays");
  assert.equal(prevented, 6, "the page does not scroll while the focus moves");
  // Without a layout (a key list): reading order.
  press("ArrowRight", $w("dock").children[0]);
  assert.ok(w.document.activeElement === $w("dock").children[1]);
  press("ArrowDown", $w("dock").children[1]);
  assert.ok(w.document.activeElement === $w("dock").children[1], "the last key keeps the focus");
  press("ArrowLeft", $w("dock").children[1]);
  assert.ok(w.document.activeElement === $w("dock").children[0]);
  press("ArrowRight", tabs()[0]);
  assert.ok(w.document.activeElement === tabs()[1], "the tab bar too");
  // A hidden key is skipped, and keys outside a grid or the command bar are left alone.
  $w("look-box").hidden = false;
  w.document.dispatch("keydown", { key: "ArrowDown", target: $w("cmd") });
  w.document.dispatch("keydown", { key: "ArrowDown", target: $w("look-box") });
  w.document.dispatch("keydown", { key: "ArrowDown", target: $w("deck-off") });
  assert.ok(w.document.activeElement === tabs()[1], "no grid, no move");
  console.log("PASS: keyboard: exit rows by Tab, Enter and Space; arrows move inside key grids");

  // The plugin's shortcuts reach the page: the keys and the THEME menu.
  w.receive({ event: "deckTheme", id: "neutral", label: "NEUTRAL", hw: "freighter", vars: {},
    list: [{ id: "neutral", label: "NEUTRAL" }, { id: "jedi", label: "JEDI ORDER" }] });
  // MudForge keeps the keyboard in its own prompt: a shortcut takes the frame first
  // (window.focus), then a key, and draws the ring (focusVisible, or .kbd-focus).
  let framed = 0;
  w.window = w;
  w.focus = () => { framed++; };
  const asked = [];
  const spy = el => { const own = el.focus; el.focus = function (options) { asked.push(options); own.call(this, options); }; return el; };
  w.receive({ event: "keys" });
  const key = w.document.activeElement;
  assert.ok(key && key.closest(".main"), "the keyboard lands on a deck key");
  assert.equal(framed, 1, "the frame takes the keyboard first");
  assert.ok(key.classList.contains("kbd-focus"), "the key shows its ring");
  w.document.dispatch("focusout", { target: $w("cmd") });
  assert.ok(key.classList.contains("kbd-focus"), "another element losing focus leaves the ring");
  w.document.dispatch("focusout", { target: key });
  assert.equal(key.classList.contains("kbd-focus"), false, "the ring goes with the focus");
  w.receive({ event: "keys" });
  spy($w("theme-menu").children[0]);
  w.receive({ event: "themeMenu" });
  assert.equal($w("theme-menu").hidden, false);
  assert.ok(w.document.activeElement === $w("theme-menu").children[0], "on the current console");
  assert.equal(framed, 3, "Alt+Shift+T takes the frame too, or arrows and Escape stay in MudForge");
  assert.deepEqual(plain(asked.splice(0)), [{ focusVisible: true }], "with a visible ring");
  assert.ok($w("theme-menu").children[0].classList.contains("kbd-focus"));
  assert.equal(key.classList.contains("kbd-focus"), false, "one ring at a time");
  $w("theme-menu").children[0].classList.remove("kbd-focus");
  $w("cmd").focus();
  w.receive({ event: "keys" });
  assert.equal($w("theme-menu").hidden, false, "Alt+Shift+K with the menu open keeps it open");
  assert.ok(w.document.activeElement === $w("theme-menu").children[0], "and puts the keyboard on its current console");
  assert.ok($w("theme-menu").children[0].classList.contains("kbd-focus"));
  const items = $w("theme-menu").children;
  press("ArrowRight", items[0]);
  assert.ok(w.document.activeElement === items[1], "arrows walk the consoles");
  w.document.dispatch("keydown", { key: "Escape", target: items[1] });
  assert.equal($w("theme-menu").hidden, true);
  assert.ok(w.document.activeElement === $w("theme-btn"), "Escape gives the keyboard back to THEME");
  assert.equal($w("theme-btn").getAttribute("aria-expanded"), "false");
  w.receive({ event: "themeMenu" });
  w.receive({ event: "themeMenu" });
  assert.equal($w("theme-menu").hidden, true, "the shortcut closes it too");
  w.document.dispatch("keydown", { key: "Escape" });
  assert.ok(w.document.activeElement === $w("theme-btn"), "Escape with the menu shut moves nothing");
  $w("theme-btn").click();
  w.posted.splice(0);
  $w("theme-menu").children[1].click();
  assert.ok(w.document.activeElement === $w("theme-btn"), "after a choice the keyboard is back on THEME");
  assert.deepEqual(w.posted.splice(0), [["theme", { id: "jedi" }]]);
  // By keyboard alone: Enter on THEME (a button: a click), arrows, then Escape back on THEME.
  $w("theme-btn").focus();
  $w("theme-btn").click();
  assert.equal($w("theme-menu").hidden, false);
  const open = w.document.activeElement;
  assert.ok(open.closest(".theme-menu"), "Enter on THEME puts the keyboard in the menu");
  press("ArrowRight", open);
  assert.ok(w.document.activeElement !== open, "arrows walk the consoles");
  let stopped = 0;
  w.document.dispatch("keydown", { key: "Escape", target: w.document.activeElement, preventDefault() { stopped++; } });
  assert.equal($w("theme-menu").hidden, true);
  assert.ok(w.document.activeElement === $w("theme-btn"), "Escape gives the keyboard back to THEME");
  assert.equal(stopped, 1, "and goes no further");
  // Inside the page MudForge's macros never see the keys: the page sends the deck's own
  // shortcuts (the list comes from Lua on ready) by where the key is, so Alt on a Mac works too.
  w.receive({ event: "shortcuts", keys: { "Alt+Shift+T": true, "Alt+Shift+K": true, "Alt+Shift+Left": true } });
  w.posted.splice(0);
  let held = 0;
  const chord = (code, mods, target) => w.document.dispatch("keydown", Object.assign({ code, key: "x", target, preventDefault() { held++; } }, mods));
  const alt = { altKey: true, shiftKey: true };
  chord("KeyT", alt, $w("theme-btn"));
  chord("ArrowLeft", Object.assign({ key: "ArrowLeft" }, alt), grid[1]);
  assert.ok(w.document.activeElement === $w("theme-btn"), "Alt+Shift+Left switches the panel, it does not walk the grid");
  chord("KeyK", alt, $w("cmd"));
  assert.deepEqual(w.posted.splice(0), [["shortcut", { key: "Alt+Shift+T" }], ["shortcut", { key: "Alt+Shift+Left" }], ["shortcut", { key: "Alt+Shift+K" }]]);
  assert.equal(held, 3, "the page keeps the chord (no Mac letter typed into the command bar)");
  chord("KeyD", alt, $w("theme-btn"));
  chord("KeyT", { altKey: true, shiftKey: true, ctrlKey: true }, $w("theme-btn"));
  chord("KeyT", { altKey: true, shiftKey: true, metaKey: true }, $w("theme-btn"));
  chord("KeyT", { shiftKey: true }, $w("theme-btn"));
  chord("Digit1", alt, $w("theme-btn"));
  chord(undefined, alt, $w("theme-btn"));
  assert.deepEqual(w.posted.splice(0), [], "other keys and chords are left alone");
  assert.equal(held, 3);
  console.log("PASS: plugin shortcuts focus the deck keys and open the THEME menu; the menu works by keyboard");
}

{ // Fix batch 2026-12-03: HERE rows open the room panel's menu (ROOM-02); a refused move jolts the ROOM column (ROOM-04).
  const w = page(true);
  const $w = id => w.document.getElementById(id);
  const menus = [];
  w.mudforge.showMenu = (items, a, b) => { menus.push({ items, a, b }); return true; };
  const actions = [{ id: "look", command: "look", syntax: "look <character>" }, { id: "kill", command: "kill", syntax: "kill <victim>" }];
  const roomView = extra => view({ room: Object.assign({ name: "Lobby", area: "", description: [], entities: ["A clerk.", "A crate."],
    exits: [], actions, effect: false }, extra) });
  w.receive({ event: "view", view: roomView() });
  const rows = $w("room-here").children;
  assert.equal(deep(rows[1]), "☰ A crate.");
  // ROOM-08: the skin's tint, else the console's own colour.
  w.receive({ event: "view", view: roomView({ entities: ["A blue-skinned Twi'lek.", "A man."],
    here: [{ text: "A blue-skinned Twi'lek.", tint: "#5AA9FF" }, { text: "A man." }] }) });
  assert.equal($w("room-here").children[0].children[1].style.color, "#5AA9FF", "the skin tints the name");
  assert.equal($w("room-here").children[1].children[1].style.color, undefined, "no skin word: the console's own");
  w.receive({ event: "view", view: roomView() });
  assert.equal(rows[1].getAttribute("role"), "button", "the keyboard reaches a HERE row");
  const opened = rows[1].dispatch("contextmenu", { clientX: 5, clientY: 6 });
  assert.ok(opened.prevented, "the browser's own menu is replaced");
  assert.equal(menus[0].items[0].text, "A crate.");
  assert.equal(menus[0].items.slice(2).map(i => i.id).join(), "look:2,kill:2");
  assert.equal(menus[0].items[3].text, "kill …  (kill <victim>)");
  assert.equal(menus[0].a.clientX, 5, "at the pointer");
  rows[0].click();
  assert.equal(menus[1].items[2].id, "look:1", "a click (or Enter) opens it too");
  w.posted.splice(0);
  // The jolt: once per refused move.
  const col = $w("room-col");
  assert.ok(!col.classList.contains("bump-a") && !col.classList.contains("bump-b"));
  w.receive({ event: "view", view: roomView({ effect: { kind: "invalidMove", reason: "Alas, you cannot go that way.", seq: 1 } }) });
  assert.ok(col.classList.contains("bump-a"));
  assert.equal(col.getAttribute("title"), "Alas, you cannot go that way.");
  w.receive({ event: "view", view: roomView({ effect: { kind: "invalidMove", reason: "Alas, you cannot go that way.", seq: 1 } }) });
  assert.ok(col.classList.contains("bump-a"), "the same effect does not replay");
  w.receive({ event: "view", view: roomView({ effect: { kind: "invalidMove", seq: 2 } }) });
  assert.ok(col.classList.contains("bump-b") && !col.classList.contains("bump-a"));
  assert.equal(col.getAttribute("title"), "");
  assert.deepEqual(w.posted.splice(0), [], "the menu answers as menuselect; the jolt sends nothing");
  console.log("PASS: HERE rows open the entity menu and a refused move jolts the ROOM column");
}

{ // ONB-04 in the RP LOG: a row the game-links reader tagged is a link (the tag may come first).
  const w = page(true);
  const $w = id => w.document.getElementById(id);
  const menus = [];
  w.mudforge.showMenu = (items, a) => { menus.push({ items, a }); return true; };
  const row = id => $w("lotj-term-out").children.find(r => r.getAttribute("data-id") === String(id));
  w.receive({ event: "link", id: 5, commands: ["changes 12"] });
  w.receive({ event: "term.lines", lines: [{ id: 5, text: "( 12) Fixed hyperdrive on Kuat by Admin" }, { id: 6, text: "Visit a:/x/ b:/y/" }] });
  assert.ok(row(5).classList.contains("glink") && row(5).getAttribute("title") === "changes 12", "the tag waited for its row");
  assert.equal(row(5).getAttribute("role"), "link");
  w.posted.splice(0);
  row(5).click();
  assert.deepEqual(w.posted.splice(0), [["follow", { id: 5, index: 1 }]]);
  w.receive({ event: "link", id: 6, commands: ["datanet a:/x/", "datanet b:/y/"] });
  row(6).dispatch("click", { clientX: 3, clientY: 4 });
  assert.equal(menus[0].items.slice(2).map(i => i.id).join(), "link:6:1,link:6:2", "several commands: a menu");
  assert.equal(menus[0].items[3].text, "datanet b:/y/");
  w.receive({ event: "link", id: 6, commands: ["datanet a:/x/", "datanet b:/y/"] });
  row(6).click();
  assert.equal(menus.length, 2, "tagged twice: one handler");
  assert.deepEqual(w.posted.splice(0), [], "the menu answers as menuselect");
  console.log("PASS: RP LOG rows tagged as links send their command or open a menu");
}

{ // A reset RP LOG (the page reloaded, or DECK came back) gets its links again on new rows.
  const w = page(true);
  const row = id => w.document.getElementById("lotj-term-out").children.find(r => r.getAttribute("data-id") === String(id));
  w.receive({ event: "term.lines", lines: [{ id: 8, text: "( 1) a by b on c" }] });
  w.receive({ event: "link", id: 8, commands: ["changes 1"] });
  w.receive({ event: "term.reset", lines: [{ id: 8, text: "( 1) a by b on c" }], secret: false });
  w.receive({ event: "link", id: 8, commands: ["changes 1"] });
  w.posted.splice(0);
  row(8).click();
  assert.deepEqual(w.posted.splice(0), [["follow", { id: 8, index: 1 }]], "the new row is a link too");
  console.log("PASS: links come back on a reset RP LOG");
}

{ // MAP-03: a move inside the same area asks the map to follow your room (it pans only off-centre).
  const w = page(true);
  const map = current => ({ area: "Hotel | Shadowhaven", floor: 0, floors: [0], current, links: [], trail: [],
    nodes: [{ num: 1, name: "Lobby", gx: 0, gy: 0 }, { num: 2, name: "Lobby", gx: -1, gy: 0, z: 0 }] });
  w.receive({ event: "view", view: view({ map: map(1) }) });
  assert.equal(w.gfx.homes.length, 1, "a new area homes the camera");
  assert.equal(w.gfx.follows.length, 0);
  w.receive({ event: "view", view: view({ map: map(1) }) });
  assert.equal(w.gfx.follows.length, 0, "the same room: nothing");
  w.receive({ event: "view", view: view({ map: map(2) }) });
  assert.deepEqual(JSON.parse(JSON.stringify(w.gfx.follows)), [[{ gx: -1, gy: 0, z: 0 }, 24]], "a move: follow the new room");
  assert.equal(w.gfx.homes.length, 1, "no jump back to RECENTER's view");
  w.receive({ event: "view", view: view({ map: Object.assign(map(9), {}) }) });
  assert.equal(w.gfx.follows.length, 1, "a room not on the map: nothing to follow");
  console.log("PASS: the deck map follows your room after a move");
}

{ // I18N-02: a new language relabels the chrome and draws the last view and theme again.
  const w = page(true);
  const $w = id => w.document.getElementById(id);
  w.receive({ event: "deckTheme", id: "jedi", label: "JEDI ORDER", list: [{ id: "jedi", label: "JEDI ORDER", suggested: true }] });
  w.receive({ event: "view", view: view({ place: "ship", map: { area: "", floor: 2, floors: [2], nodes: [], links: [], trail: [] } }) });
  w.receive({ event: "i18n", lang: "pt-BR", strings: locale.strings("pt-BR") });
  assert.equal($w("conn").textContent, "CONECTADO · LOTJ");
  assert.equal($w("theme-btn").textContent, "TEMA JEDI ORDER · ⚙");
  assert.equal($w("map-title").textContent, "SEM DADOS DO MAPA");
  assert.equal($w("map-sub").textContent, "CONVÉS 2");
  assert.equal($w("target-name").textContent, "SEM ALVO");
  assert.equal($w("sys-hyper").textContent, "○ não pronto");
  assert.equal($w("cmd").getAttribute("aria-label"), "Comando");
  assert.ok($w("theme-menu").children.some(b => b.title === "O console cuja história lembra a do seu clã"));
  const fresh = page(false);
  fresh.receive({ event: "i18n", lang: "pt-BR", strings: locale.strings("pt-BR") });
  assert.equal(fresh.document.getElementById("theme-btn").textContent, "TEMA NEUTRO · ⚙", "no theme yet: neutral");
  console.log("PASS: pt-BR deck chrome, view and theme");
}

{ // UI-09: MORE ▾ and the CONTACTS rows open a menu by right click, long press and the keyboard.
  const w = page(true);
  const $w = id => w.document.getElementById(id);
  const menus = [];
  w.mudforge.showMenu = (items, a, b) => { menus.push({ items, a, b }); return true; };
  w.receive({ event: "view", view: view({ keys: [{ id: "search", label: "SEARCH", color: "amber" },
    { id: "more", label: "MORE ▾", color: "off", menu: [{ id: "save", label: "SAVE" }, { id: "quit", label: "QUIT ▸" }] }] }) });
  const more = $w("actions").children[1];
  assert.equal(more.getAttribute("aria-haspopup"), "menu");
  more.rect = { left: 10, bottom: 30 };
  w.posted.splice(0);
  more.click();
  assert.equal(menus[0].items.map(i => i.id).join(), "key:save,key:quit");
  assert.equal(menus[0].a, 18, "a press (or Enter) opens it under the key");
  assert.equal(menus[0].b, 30);
  assert.deepEqual(w.posted.splice(0), [], "MORE sends nothing itself; the menu answers as menuselect");
  more.dispatch("keydown", { key: "ContextMenu" });
  more.dispatch("keydown", { key: "F10", shiftKey: true });
  more.dispatch("keydown", { key: "F10" });
  assert.equal(menus.length, 3, "the ContextMenu key and Shift+F10 open it; F10 alone does not");
  more.dispatch("touchstart", { touches: [{ clientX: 4, clientY: 5 }] });
  more.dispatch("touchmove");
  w.tick();
  assert.equal(menus.length, 3, "a move cancels the long press");
  more.dispatch("touchstart", { touches: [{ clientX: 4, clientY: 5 }] });
  assert.equal(w.timers[w.timers.length - 1].ms, 500);
  w.tick();
  assert.equal(menus.length, 4, "a long press opens it");
  assert.equal(menus[3].a.clientX, 4, "where the finger is");
  assert.ok(more.dispatch("touchend").prevented, "no click after a long press");
  assert.ok(more.dispatch("contextmenu", { clientX: 4, clientY: 5 }).prevented);
  assert.equal(menus.length, 4, "the touch's own contextmenu does not open it twice");
  w.clock += 2000;
  assert.ok(!more.dispatch("touchend").prevented, "a later tap clicks");
  more.dispatch("contextmenu", { clientX: 7, clientY: 8 });
  assert.equal(menus[4].a.clientX, 7, "a right click opens it at the pointer");
  $w("actions").children[0].click();
  assert.deepEqual(w.posted.splice(0), [["key", { id: "search" }]], "a plain key still sends itself");
  // A CONTACTS row: a click targets, the menu names the contact by its row.
  const ship = extra => view(Object.assign({ place: "ship", contacts: [{ name: "Junker 24", dx: 1, dy: 0, dz: 0, dist: 1 },
    { name: "Kuat", dx: 2, dy: 0, dz: 0, dist: 2 }] }, extra));
  w.receive({ event: "view", view: ship({ contactMenu: [{ id: "target", label: "TARGET" }, { id: "hail", label: "HAIL ▸" }] }) });
  const row = $w("contacts").children[1];
  assert.ok(row.title.length > 0, "the row says it has a menu");
  row.dispatch("contextmenu", { clientX: 1, clientY: 1 });
  assert.equal(menus[5].items[0].text, "Kuat");
  assert.equal(menus[5].items.slice(2).map(i => i.id).join(), "contact:target:2,contact:hail:2");
  row.click();
  assert.deepEqual(w.posted.splice(0), [["lock", { name: "Kuat" }]]);
  // The radar's points have the same menu (right click or long press on the 3D radar).
  w.gfx.radar.opts.onMenu("Kuat", { clientX: 5, clientY: 6 });
  assert.equal(menus[6].items[0].text, "Kuat");
  assert.equal(menus[6].items.slice(2).map(i => i.id).join(), "contact:target:2,contact:hail:2");
  assert.equal(menus[6].a.clientX, 5, "at the pointer");
  const before = menus.length;
  w.gfx.radar.opts.onMenu("Gone", { clientX: 5, clientY: 6 });
  assert.equal(menus.length, before, "a point no longer on the radar opens nothing");
  w.receive({ event: "view", view: ship({}) });
  $w("contacts").children[0].dispatch("keydown", { key: "ContextMenu" });
  assert.equal(menus[7].items.length, 2, "no commands known: the name only");
  console.log("PASS: MORE ▾ and CONTACTS menus open by right click, long press and the keyboard");
}
{ // SHIP-02 + UI-09: the cockpit canopy's flight menu opens through menuOn.
  const w = page(true, null, true);
  const $w = id => w.document.getElementById(id);
  const menus = [];
  w.mudforge.showMenu = (items, a, b) => { menus.push({ items, a, b }); return true; };
  const canopy = $w("cp-canopy");
  assert.ok(canopy.dispatch("contextmenu", { clientX: 3, clientY: 4 }).prevented);
  assert.equal(menus.length, 0, "no cockpit yet: an empty list opens nothing");
  w.receive({ event: "view", view: view({ place: "ship", cockpit: { space: true, hdg: { yaw: 0, pitch: 0 }, source: "move", streak: 0,
    blips: [{ name: "Junker 24", category: "ship", dist: 9, ahead: true, inView: true, u: 0, v: 0 }],
    menu: [{ id: "autotrack", label: "AUTOTRACK" }], contactMenu: [{ id: "matchvector", label: "MATCHVECTOR" }] } }) });
  canopy.dispatch("contextmenu", { clientX: 3, clientY: 4, target: $w("cp-sky") });
  assert.equal(menus[0].items.map(i => i.id || i.text || "-").join(), "COCKPIT,-,cockpit:autotrack");
  canopy.dispatch("touchstart", { touches: [{ clientX: 6, clientY: 7 }], target: $w("cp-blips").children[0] });
  w.tick();
  assert.equal(menus[1].items.slice(2).map(i => i.id).join(), "cockpit:matchvector:1", "a long press on a contact names it");
  assert.equal(menus[1].a.clientX, 6);
  canopy.rect = { left: 20, bottom: 50 };
  canopy.dispatch("keydown", { key: "ContextMenu" });
  assert.equal(menus[2].items[0].text, "COCKPIT", "the keyboard opens the canopy's menu under it");
  assert.equal(menus[2].a, 28);
  console.log("PASS: the cockpit canopy's menu opens by right click, long press and the keyboard");
}

{ // UI-17: a legend opens by a tap (iOS does not focus a tapped button); a tap outside closes it.
  const w = page(true);
  const wraps = w.document.querySelectorAll(".legend-wrap");
  assert.ok(wraps.length >= 3, "the colour legend and the map and radar legends");
  const [first, second] = wraps;
  const btn = first.children[0];
  first.dispatch("click", { target: btn });
  assert.ok(first.classList.contains("open"), "a tap opens it");
  assert.equal(btn.getAttribute("aria-expanded"), "true");
  second.dispatch("click", { target: second.children[0] });
  assert.ok(second.classList.contains("open"));
  assert.ok(!first.classList.contains("open"), "one legend at a time");
  const tip = second.children.find(c => c.classList.contains("legend-tip"));
  second.dispatch("click", { target: tip });
  assert.ok(second.classList.contains("open"), "a tap inside the legend keeps it");
  w.document.dispatch("pointerdown", { target: tip });
  assert.ok(second.classList.contains("open"));
  w.document.dispatch("pointerdown", { target: w.document.getElementById("room-name") });
  assert.ok(!second.classList.contains("open"), "a tap outside closes it");
  assert.equal(second.children[0].getAttribute("aria-expanded"), "false");
  first.dispatch("click", { target: btn });
  first.dispatch("click", { target: btn });
  assert.ok(!first.classList.contains("open"), "a second tap on its key closes it");
  console.log("PASS: legends open by a tap and close on a second tap or a tap outside");
}

{ // A room read from its text alone (no Room.Info): the map says it has no data for it.
  const w = page(true);
  w.receive({ event: "view", view: view({ room: { name: "Training", area: "", description: [], entities: [], exits: [], mapless: true } }) });
  assert.equal(w.document.getElementById("map-nodata").hidden, false);
  console.log("PASS: a room with no map data says so on the map");
}

{ // DECK-27: the skills bar at the bottom: the learned live skills by class; a click uses one.
  const w = page(true);
  const $w = id => w.document.getElementById(id);
  w.receive({ event: "view", view: view() });
  assert.equal($w("skills").hidden, true, "no skills known: no bar");
  w.receive({ event: "view", view: view({ skills: [
    { id: "combat", label: "Combat", keys: [{ id: "kick", label: "KICK" }, { id: "throw", label: "THROW ▸" }] },
    { id: "medical", label: "Medical", keys: [{ id: "first aid", label: "FIRST AID ▸" }] }] }) });
  assert.equal($w("skills").hidden, false);
  const groups = $w("skills").children;
  assert.equal(groups.length, 2);
  assert.equal(deep(groups[0].children[0]), "Combat", "the class names its group");
  assert.equal(groups[0].children.length, 3);
  assert.ok(groups[1].children[1].title.length > 0, "a skill key has a tip");
  w.posted.splice(0);
  groups[1].children[1].click();
  assert.deepEqual(w.posted.splice(0), [["skill", { id: "first aid" }]]);
  console.log("PASS: the skills bar shows the classes' keys and sends the skill");
}

{ // PERF-01 (live 2026-12-08): the game sends a view about every 2 s in flight, and each one
  // rebuilt every key: new keys repaint their wear and fitty measures them again (~100 ms a time).
  // A box whose data did not change keeps its elements; a contact that only moved keeps its row.
  const w = page(true);
  const $w = id => w.document.getElementById(id);
  const menus = [];
  w.mudforge.showMenu = (items, a) => { menus.push({ items, a }); return true; };
  const ship = (dist, names) => view({ place: "ship", contactMenu: [{ id: "course", label: "COURSE" }],
    contacts: (names || ["Junker 24", "Kuat"]).map((name, i) => ({ name, dx: i + 1, dy: 0, dz: 0, dist: i ? 2 : dist })) });
  w.receive({ event: "view", view: ship(1) });
  const laserKey = $w("weapons").children[0], row = $w("contacts").children[0], fits = w.gfx.fits;
  w.receive({ event: "view", view: ship(1) });
  assert.ok($w("weapons").children[0] === laserKey, "the same view keeps the same keys");
  assert.ok($w("contacts").children[0] === row, "and the same contact rows");
  assert.equal(w.gfx.fits, fits, "nothing new to fit");
  w.receive({ event: "view", view: ship(7) });
  assert.ok($w("contacts").children[0] === row, "a contact that moved keeps its row");
  assert.deepEqual(texts(row), ["JUNKER 24", "7 0"], "with its new distance");
  assert.ok($w("weapons").children[0] === laserKey);
  row.dispatch("contextmenu", { clientX: 1, clientY: 1 });
  assert.equal(menus[0].items[0].text, "Junker 24");
  assert.equal(menus[0].items.slice(2).map(i => i.id).join(), "contact:course:1", "the kept row's menu still names it");
  w.posted.splice(0);
  row.click();
  assert.deepEqual(w.posted.splice(0), [["lock", { name: "Junker 24" }]]);
  w.receive({ event: "view", view: ship(7, ["Kuat"]) });
  assert.deepEqual(texts($w("contacts").children[0]), ["KUAT", "7 0"], "another list draws its own rows");
  assert.equal($w("contacts").children.length, 1);
  console.log("PASS: a view that did not change keeps the deck's keys and rows (PERF-01)");
}

// UI-11: every control the deck drew in this run (static or made by the
// script, buttons and role="button" rows) carries a hover tip.
{
  env.LotjI18n.apply();
  const bare = document.all.filter(n => (n.tagName === "BUTTON" || n.getAttribute("role") === "button")
    && !n.getAttribute("data-tip") && !n.getAttribute("title") && !n.title);
  assert.deepEqual(bare.map(n => (n.getAttribute("id") || n.className) + " " + (n.textContent || "").trim()), [],
    "every deck control has a hover tip");
  console.log("PASS: every deck control has a hover tip (UI-11)");
}
