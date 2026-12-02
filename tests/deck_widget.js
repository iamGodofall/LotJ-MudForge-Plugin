// Fixed deck page (Figma 19:1870): ground and helm screens from the view,
// the own terminal as the RP LOG (time stamps, chat tags that may arrive
// before their line), the command bar modes and history, and every key post.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const DECK = "src/adapters/ui/lotj-deck.lua";
const TERM = "src/adapters/ui/lotj-terminal.lua";
const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(DECK, "utf8"))[1];
const markup = /local MARKUP = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(TERM, "utf8"))[1];

const time = { h: 9, m: 5 };
function FakeDate() { return { getHours: () => time.h, getMinutes: () => time.m }; }

function page(withTerminal, only) {
  // only: one marked part, as lotj-layout parts shows it.
  const part = only ? /<!--part:NAME-->([\s\S]*?)<!--\/part-->/.source.replace("NAME", only) : null;
  const back = /local BACK = '([^']*)'/.exec(fs.readFileSync(DECK, "utf8"))[1];
  const html = only ? '<div id="deck" class="deck part" data-place="ground"><main class="main">' + new RegExp(part).exec(body)[1] + "</main>" + back + "</div>" : body;
  const env = sandbox(html.replace("@TERMINAL@", withTerminal ? markup : ""));
  env.Date = FakeDate;
  widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
  if (withTerminal) widgetScript.run(TERM, env);
  widgetScript.run(DECK, env);
  return env;
}

const env = page(true);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);
assert.deepEqual(take(), [["term.ready", {}], ["ready", {}]]);
const kids = id => $(id).children;
const roomsOf = () => kids("map-rooms").filter(n => String(n.className).startsWith("room"));
const drawn = () => kids("map-rooms").filter(n => n.getAttribute("class") !== "grid" && n.getAttribute("class") !== "grid far");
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
  filters: [{ id: "all", label: "ALL", color: "amber", active: true }, { id: "tell", label: "TELL·1", color: "blue" }],
  dock: [{ id: "datapad", label: "DP", hint: "datapad", color: "amber" }, { id: "inventory", label: "INV", color: "off" }],
}) });
assert.equal($("helm-title").textContent, "");
assert.equal(kids("top-items").length, 3);
assert.equal(kids("top-items")[0].children[1].children[0].style.width, "50%");
assert.equal(kids("top-items")[2].children.length, 1, "no bar without a level");
assert.equal($("room-name").textContent, "Docking Bay 94");
assert.equal(kids("room-desc").length, 1); assert.equal(kids("room-desc")[0].textContent, "A hangar with a ship.", "the description is one paragraph");
assert.equal($("room-area").textContent, "MOS EISLEY");
assert.equal(kids("room-here")[0].textContent, "☰ Ruhn");
assert.equal($("here-label").hidden, false);
assert.deepEqual(texts(kids("exits")[0]).slice(0, 3), ["N", "Corridor", "2 people"]);
assert.equal(kids("exits")[1].children[1].textContent, "up", "no name: the direction");
assert.equal(kids("actions")[1].className, "dk off", "no colour: an unlit cap");
assert.equal(kids("actions")[0].className, "dk amber");
assert.equal($("map-title").textContent, "MOS EISLEY");
assert.equal($("map-sub").textContent, "DECK 0");
assert.equal($("map-svg").getAttribute("viewBox"), "-150 -150 300 300", "the view is centred on the camera");
assert.deepEqual(drawn().slice(0, 3).map(n => n.getAttribute("class")), ["plate", "plate-label", "corridor"],
  "a floor: its plate, its corridors, then its rooms");
assert.equal(drawn()[1].textContent, "DECK 0");
const bay = roomsOf().find(g => g.getAttribute("data-vnum") === "1");
assert.equal(bay.className, "room here");
const faces = bay.children.map(p => p.getAttribute("class")).filter(c => ["lf", "rt", "top"].includes(c));
assert.ok(faces.length === 3 && faces[2] === "top", "a room is a cube: two sides that face the camera and its top");
assert.ok(bay.children[0].getAttribute("class") === "shadow" && Number(bay.getAttribute("opacity")) > 0, "a cube casts a shadow and fades with distance");
assert.ok(bay.children.filter(p => p.getAttribute("class") === "lf" || p.getAttribute("class") === "rt").every(p => /brightness\(/.test(p.getAttribute("style"))), "its sides are lit by how they face the light");
assert.ok(kids("map-rooms").some(n => n.getAttribute("class") === "grid"), "the floor plate carries a perspective grid");
assert.equal(kids("map-trail").length, 1, "the trail joins rooms on the map; a missing room is skipped");
assert.equal($("places-menu").hidden, true, "places wait in a dropdown");
$("map-places").click();
assert.equal($("places-menu").hidden, false);
assert.equal(roomsOf().length, 2);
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
roomsOf().find(g => g.getAttribute("data-vnum") === "2").dispatch("click");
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
// The 3D camera: on your room; + − and the wheel zoom, ⟲ ⟳ turn, a drag pans,
// a right-drag (or Shift+drag) turns and tilts; a drag never walks.
const map3d = { area: "Mos Eisley | Tatooine", floor: 0, floors: [1, 0], current: 1, trail: [],
  links: [{ from: 1, to: 4, vertical: true, far: true }],
  nodes: [{ num: 1, name: "Bay", gx: 0, gy: 0 }, { num: 4, name: "Loft", gx: 0, gy: 0, far: true, z: 1 }] };
$("map-svg").getBoundingClientRect = () => ({ left: 0, top: 0, width: 600, height: 400 });
env.receive({ event: "view", view: view({ map: map3d }) });
assert.equal($("map-svg").getAttribute("viewBox"), "-300 -200 600 400", "the view follows the map's size");
const pos = vnum => { const g = roomsOf().find(r => r.getAttribute("data-vnum") === String(vnum));
  return g.children.find(p => p.getAttribute("class") === "top").getAttribute("points"); };
const loft = roomsOf().find(g => g.getAttribute("data-vnum") === "4");
assert.equal(loft.className, "room far", "another floor is dimmed");
assert.equal(kids("map-links")[0].getAttribute("class"), "v far", "an up/down exit is a lift line between floors");
const topY = vnum => Math.min(...pos(vnum).split(" ").map(p => Number(p.split(",")[1])));
assert.ok(topY(4) < topY(1) - 20, "the floor above is drawn well above, not beside");
assert.deepEqual(drawn().map(n => n.getAttribute("class") || n.className),
  ["plate", "plate-label", "room here", "plate far", "plate-label far", "room far"], "lower floor first, each on its plate");
const spanOf = vnum => { const xs = pos(vnum).split(" ").map(p => Number(p.split(",")[0])); return Math.max(...xs) - Math.min(...xs); };
const before = spanOf(1);
$("map-zoom-in").click();
assert.ok(spanOf(1) > before, "+ zooms in");
$("map-zoom-out").click();
assert.ok(Math.abs(spanOf(1) - before) < 0.01, "− zooms back");
$("map-svg").dispatch("wheel", { deltaY: 100 });
assert.ok(spanOf(1) < before, "wheel down zooms out");
$("map-svg").dispatch("wheel", { deltaY: -100, preventDefault() {} });
const turned = pos(1);
$("map-turn-left").click();
assert.notEqual(pos(1), turned, "⟲ turns the map");
$("map-turn-right").click();
assert.equal(pos(1), turned, "⟳ turns it back");
const start = pos(1);
$("map-svg").dispatch("mousemove", { clientX: 50, clientY: 50 });
assert.equal(pos(1), start, "no drag: the camera stays");
$("map-svg").dispatch("mousedown", { clientX: 100, clientY: 100, button: 0 });
assert.ok($("map-svg").classList.contains("panning"));
$("map-svg").dispatch("mousemove", { clientX: 160, clientY: 130 });
const panned = pos(1);
assert.notEqual(panned, start, "a drag pans");
take();
roomsOf()[0].dispatch("click");
assert.deepEqual(take(), [], "the click that ends a drag does not walk");
$("map-svg").dispatch("mouseup");
assert.ok(!$("map-svg").classList.contains("panning"));
$("map-svg").dispatch("mousedown", { clientX: 100, clientY: 100, button: 2 });
$("map-svg").dispatch("mousemove", { clientX: 140, clientY: 400 });
const orbited = pos(1);
assert.notEqual(orbited, panned, "a right-drag turns and tilts");
$("map-svg").dispatch("mouseleave");
$("map-svg").dispatch("mousedown", { clientX: 0, clientY: 0, shiftKey: true });
$("map-svg").dispatch("mousemove", { clientX: 0, clientY: -900 });
$("map-svg").dispatch("mouseup");
$("map-svg").dispatch("contextmenu", { preventDefault() { this.stopped = true; } });
$("map-svg").dispatch("mousedown", { clientX: 100, clientY: 100 });
$("map-svg").dispatch("mousemove", { clientX: 100, clientY: 100 });
$("map-svg").dispatch("mouseleave");
roomsOf()[0].dispatch("click");
assert.deepEqual(take(), [["walk", { vnum: 1 }]], "a click without movement walks");
$("map-recenter").click();
const homed = pos(1), xs = homed.split(" ").map(p => Number(p.split(",")[0]));
assert.ok(Math.abs(Math.max(...xs) + Math.min(...xs)) < 0.01 && homed !== orbited, "RECENTER puts the camera back on your room");
take();
env.receive({ event: "view", view: view({ map: Object.assign({}, map3d, { area: "Kuat" }) }) });
assert.equal(pos(1), homed, "another area starts on your room again");
env.receive({ event: "view", view: view({ map: Object.assign({}, map3d, { area: "Nar", current: 99 }) }) });
assert.equal(roomsOf().length, 2, "your room not on the map: the area's origin");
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
// Helm screen: stations, pilot keys, calculate, systems, radar, target.
env.receive({ event: "view", view: view({
  place: "ship", combat: true, channel: "tell",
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
  radarKeys: [{ id: "radar", label: "RADAR", color: "amber" }, { id: "chaff", label: "CHAFF", color: "amber" }],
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
assert.equal($("radar-rng").textContent, "5000");
assert.equal($("radar-meta").textContent, "RNG 5000");
assert.equal($("contacts-title").textContent, "CONTACTS · 4");
assert.deepEqual(kids("radar-blips").map(g => g.className), ["blip target", "blip world", "blip world", "blip world"]);
assert.equal(kids("radar-blips")[0].children[3].textContent, "JUNKER 24 +120");
assert.equal(kids("radar-blips")[1].children[2].textContent, "KUAT STATION −40");
assert.equal(kids("radar-blips")[2].children[2].textContent, "TATOOINE 0");
assert.deepEqual(texts(kids("contacts")[0]), ["▸ JUNKER 24 TARGET", "354 +120"]);
assert.equal($("target-status").textContent, "TARGET · SENT");
assert.equal($("target-name").textContent, "JUNKER 24");
assert.equal($("target-info").textContent, "354 u · Δz +120");
assert.equal(kids("weapons")[1].className, "weapon on");
assert.equal($("fire-label").textContent, "FIRE MISSILE");
assert.equal($("rp").getAttribute("data-filter"), "tell");
assert.equal(kids("radar-keys")[1].className, "rk");
console.log("PASS: the helm screen draws stations, systems, radar, contacts and the target");

take();
kids("stations")[2].click();
kids("pilot")[0].click();
$("calc").click();
$("hyper").click();
kids("radar-blips")[1].dispatch("click");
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
env.receive({ event: "deckTheme" });
assert.equal($("theme-btn").textContent, "THEME NEUTRAL · ⚙", "an empty message falls back to neutral");
assert.equal(env.document.documentElement.getAttribute("data-hw"), "freighter");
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
kids("char-body")[0].children[1].children[0].click();
kids("char-body")[0].children[1].children[2].click();
kids("char-tabs")[2].click();
$("char-refresh").click();
$("char-close").click();
assert.deepEqual(take(), [["char", { op: "act", a: "look", b: "datapad" }], ["char", { op: "act", a: "drop", b: "datapad" }],
  ["char", { op: "tab", a: "stats" }], ["char", { op: "refresh" }], ["char", { op: "close" }]]);
env.receive({ event: "view", view: charView({ inventory: [{ name: "A datapad", key: "datapad", count: 1 }], equipment: [{ slot: "worn on head", name: "A helmet", condition: "", key: "helmet" }] }) });
assert.equal(kids("char-body").length, 3, "carried, then WORN and the worn items");
assert.ok(deep(kids("char-body")[1]).includes("WORN") && deep(kids("char-body")[2]).includes("worn on head"));
kids("char-body")[2].children[1].children[1].click();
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
env.receive({ event: "view", view: charView({ tab: "who", who: { sections: [{ title: "Immortal Staff", people: ["[Co-Owner] Rojan"] }], notes: ["66 players online."] } }) });
assert.ok(deep($("char-body")).includes("IMMORTAL STAFF") && deep($("char-body")).includes("66 players online."));
env.receive({ event: "view", view: charView({ tab: "who", who: {} }) });
console.log("PASS: the CHARACTER panel draws every tab and sends its keys");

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
$("auto-head").dispatch("mousedown", { clientX: 100, clientY: 100, target: $("auto-close") });
deckBody.dispatch("mousemove", { clientX: 150, clientY: 140 });
assert.equal($("auto").style.left, undefined, "pressing a key does not drag");
$("auto-head").dispatch("mousedown", { clientX: 100, clientY: 100, target: $("auto-head") });
deckBody.dispatch("mousemove", { clientX: 150, clientY: 140 });
assert.equal($("auto").style.left, "50px");
assert.equal($("auto").style.top, "40px");
deckBody.dispatch("mousemove", { clientX: 0, clientY: 0 });
assert.equal($("auto").style.left, "0px", "never off the left edge");
deckBody.dispatch("mouseup");
deckBody.dispatch("mousemove", { clientX: 300, clientY: 300 });
assert.equal($("auto").style.left, "0px", "released: no drag");
$("char-head").dispatch("mousedown", { clientX: 1, clientY: 1, target: {} });
deckBody.dispatch("mouseup");
console.log("PASS: the AUTO panel draws loops and switches with tooltips and sends its keys");
