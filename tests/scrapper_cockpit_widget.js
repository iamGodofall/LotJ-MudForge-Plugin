const widgetScript = require("./support/widget_script.js");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const locale = require("./support/locale.js");
const { sandbox } = require("./support/mini_dom.js");

const source = fs.readFileSync("src/adapters/ui/lotj-scrapper-cockpit.lua", "utf8");
const script = source.match(/<script>([\s\S]*?)<\/script>/);
assert.ok(script, "navigation HTML must contain its bridge script");

function element() {
  const events = new Map();
  const attributes = new Map();
  return withOwner({
    textContent: "", style: {}, dataset: {}, children: [], classes: new Set(),
    classList: { add(name) { this.owner.classes.add(name); }, remove(name) { this.owner.classes.delete(name); } },
    setAttribute(name, value) { attributes.set(name, value); },
    getAttribute(name) { return attributes.get(name); },
    addEventListener(event, listener) { events.set(event, listener); },
    click() { events.get("click")?.(); },
    dispatch(type, event) { events.get(type)?.(event); },
    focus() {},
    appendChild(child) { this.children.push(child); },
    replaceChildren(fragment) { this.children = fragment.children; },
    querySelector() { return this.children.find(child => child.getAttribute("aria-pressed") === "true"); },
  });
}
function withOwner(node) { node.classList.owner = node; return node; }
const elements = new Map([...source.matchAll(/\bid="([^"]+)"/g)].map(match => [match[1], element()]));
const markers = [];
const paths = [];
let path;
const context = {
  beginPath() { path = []; },
  stroke() { paths.push(path); },
  moveTo(...point) { path.push(point); },
  lineTo(...point) { path.push(point); },
  arc() {}, fill() {}, fillRect() {},
  clearRect() { markers.length = 0; paths.length = 0; },
  fillText(...value) { markers.push(value); },
};
Object.assign(elements.get("plot"), { width: 720, height: 448, getContext: () => context,
  getBoundingClientRect: () => ({ left: 0, top: 0, width: 360, height: 224 }) });

const posted = [];
const menus = [];
let onMessage;
// UI-17: the sector menus open through the kit's LotjMenu (localize() gives it to the page).
const kit = sandbox("");
const timers = [];
kit.setTimeout = fn => timers.push(fn);
kit.clearTimeout = () => {};
kit.mudforge.showMenu = (items, event) => { menus.push({ items, event }); return true; };
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", kit);
widgetScript.run("src/adapters/ui/lotj-scrapper-cockpit.lua", {
  LotjI18n: locale.i18n(),
  LotjMenu: kit.LotjMenu,
  document: {
    getElementById: id => elements.get(id),
    createElement: element,
    createDocumentFragment: element,
  },
  mudforge: {
    send: event => posted.push(event),
    onMessage: listener => { onMessage = listener; },
    showMenu: (items, event) => { menus.push({ items, event }); return true; },
  },
});

assert.deepEqual(posted, ["ready"]);
elements.get("radar").click();
elements.get("proximity").click();
elements.get("zoom-in").click();
assert.equal(elements.get("range").textContent, "500");
assert.deepEqual(posted, ["ready", "radar", "proximity"]);
onMessage({ event: "disconnected" });
assert.match(elements.get("notice").textContent, /Connect to the game/);
onMessage({
  event: "position", position: { x: 0, y: -8, z: 2 }, scanState: "complete",
  contacts: {
    1: { name: "Above", category: "ship", x: 0, y: -8, z: 102 },
    2: { name: "Below", category: "ship", x: 0, y: -8, z: -98 },
    3: { name: "Outside", category: "ship", x: 0, y: -8, z: 802 },
  },
});
assert.equal(elements.get("position").textContent, "X 0 · Y -8 · Z 2");
assert.equal(elements.get("notice").textContent, "");
assert.equal(elements.get("contacts").children.length, 2);
const [above, below] = markers.filter(([glyph]) => glyph === "◆");
assert.equal(above[1], below[1], "height alone changes the projection vertically");
assert.ok(above[2] < below[2], "positive Z must display above negative Z");

const axisOrigin = [360, 246];
const segments = paths.filter(path => path.length === 2);
const close = (actual, expected) => Math.abs(actual - expected) < 0.01;
const segmentEndsAt = (segment, [x, y]) => close(segment[1][0], x) && close(segment[1][1], y);
for (const label of ["X", "Y", "Z"]) {
  const [, x, y] = markers.find(([glyph]) => glyph === label);
  const tip = [x - 7, y];
  assert.ok(close(Math.hypot(tip[0] - axisOrigin[0], tip[1] - axisOrigin[1]), 154),
    "the unit axes must use equal lengths in the isometric projection");
  assert.ok(segments.some(segment => segmentEndsAt(segment, tip)
    && close((segment[0][0] + tip[0]) / 2, axisOrigin[0])
    && close((segment[0][1] + tip[1]) / 2, axisOrigin[1])), "the axis must be drawn through the origin");
}
for (const marker of [above, below]) {
  assert.ok(segments.some(segment => segmentEndsAt(segment, [marker[1] + 5, marker[2] - 5])
    && close(segment[0][0], axisOrigin[0]) && close(segment[0][1], axisOrigin[1])),
  "the elevation stem must connect the contact with its ground projection");
}
elements.get("contacts").children[0].click();
assert.match(elements.get("contact-detail").textContent, /Above.*ΔZ 100/);
onMessage({ event: "position", scanState: "truncated", contacts: [] });
assert.match(elements.get("notice").textContent, /first 256 contacts/);
onMessage({ event: "position", scanState: "timeout", radarBusy: true });
assert.ok(elements.get("radar").disabled);
assert.match(elements.get("notice").textContent, /Discarding late lines/);
elements.get("tab-galaxy").click();
assert.equal(elements.get("galaxy").hidden, false);
onMessage({ event: "galaxy", systems: { 1: { name: "System A", label: "A", x: 2, y: 3 } }, location: { x: 2, y: 3 } });
const system = elements.get("galaxy-chart").children[0];
assert.equal(system.dataset.current, "true");
system.click();
assert.match(elements.get("sector-detail").textContent, /X 2 · Y 3/);

elements.get("tab-map").click();
assert.equal(elements.get("map").hidden, false);
elements.get("open-map").click();
elements.get("open-comms").click();
elements.get("fit-panel").click();
assert.deepEqual(posted, ["ready", "radar", "proximity", "select-target", "read-galaxy", "read-room", "open-map", "open-comms", "fit-panel"]);
console.log("PASS: isometric projection, contact altitude, range, and local navigation controls");

// Keyboard tabs: arrows move and wrap, other keys are ignored.
const tabState = () => ["map", "system", "galaxy"].map(id => elements.get(id).hidden);
let prevented = 0;
const key = (id, k) => elements.get("tab-" + id).dispatch("keydown", { key: k, preventDefault: () => prevented++ });
key("map", "Enter");
assert.deepEqual(tabState(), [false, true, true], "other keys keep the tab");
key("map", "ArrowRight");
assert.deepEqual(tabState(), [true, false, true]);
key("system", "ArrowLeft");
key("map", "ArrowLeft");
assert.deepEqual(tabState(), [true, true, false], "ArrowLeft from the first tab wraps to the last");
assert.equal(prevented, 3);
console.log("PASS: arrow keys move between cockpit tabs and wrap");

// Zoom out stops at the widest range.
for (let i = 0; i < 10; i++) elements.get("zoom-out").click();
assert.equal(elements.get("range").textContent, "50,000");
for (let i = 0; i < 10; i++) elements.get("zoom-in").click();
assert.equal(elements.get("range").textContent, "250");
elements.get("zoom-out").click();
console.log("PASS: zoom out and in stay within the documented ranges");

// Canvas click selects the nearest plotted ship; unknown categories still draw.
posted.length = 0;
onMessage({ event: "position", position: { x: 0, y: 0, z: 0 }, scanState: "complete",
  contacts: { 1: { name: "Raider", category: "ship", x: 100, y: 0, z: 0 }, 2: { name: "Hulk", category: "derelict", x: -100, y: 0, z: 0 } } });
const glyphs = markers.filter(([glyph]) => glyph === "◆");
assert.ok(glyphs.length >= 2, "an unknown category falls back to the ship glyph");
const plot = elements.get("plot");
for (const [, x, y] of glyphs.slice(0, 2)) plot.dispatch("click", { clientX: (x + 5) / 2, clientY: (y - 5) / 2 });
const selections = JSON.parse(JSON.stringify(posted)).filter(entry => entry === "select-target");
assert.equal(selections.length, 1, "clicking the ship marker selects it; the derelict is not targetable");
const before = posted.length;
plot.dispatch("click", { clientX: 1, clientY: 1 });
assert.equal(posted.length, before, "a click far from every contact selects nothing");
console.log("PASS: radar canvas clicks select the nearest ship");

// Room text, empty galaxy, planets, and unknown target status.
onMessage({ event: "room", name: "Docking Bay 94", zone: "Mos Eisley" });
assert.equal(elements.get("room").textContent, "Docking Bay 94 · Mos Eisley");
onMessage({ event: "room", name: "Cantina" });
assert.equal(elements.get("room").textContent, "Cantina");
onMessage({ event: "room" });
assert.equal(elements.get("room").textContent, "Waiting for room information");
onMessage({ event: "galaxy", systems: { 1: { name: "Kuat", label: "K", x: 5, y: 5, planets: "Kuat" } } });
elements.get("galaxy-chart").children[0].click();
assert.match(elements.get("sector-detail").textContent, /Kuat · X 5 · Y 5 · Kuat/);
onMessage({ event: "galaxy", systems: {} });

// GAL-02: government colour and Room.Info planet; GAL-03: right-click menu.
onMessage({ event: "galaxy", planet: "Kuat", systems: { 1: { name: "Kuat Sector", label: "Kuat", x: 5, y: -5,
  planets: { 1: "Kuat" }, government: "The Empire", color: "#56B4E9",
  menu: { 1: { id: "calc:Kuat Sector", text: "Calculate route", command: "calculate '5 -5'" },
    2: { id: "info:Kuat", text: "Kuat · info" } } },
  2: { name: "Empty", label: "Empty", x: 1, y: 1, menu: {} } } });
const [kuat, empty] = elements.get("galaxy-chart").children;
assert.equal(kuat.style.borderColor, "#56B4E9");
assert.equal(kuat.dataset.current, "true", "the Room.Info planet marks its system");
assert.equal(empty.dataset.current, "false");
kuat.click();
assert.match(elements.get("sector-detail").textContent, /Kuat Sector · X 5 · Y -5 · Kuat · The Empire/);
empty.click();
assert.match(elements.get("sector-detail").textContent, /No known planets/);
let menuPrevented = 0;
kuat.dispatch("contextmenu", { clientX: 5, clientY: 6, preventDefault: () => menuPrevented++ });
assert.equal(menus.length, 1);
const shown = JSON.parse(JSON.stringify(menus[0].items));
assert.equal(shown.length, 3);
assert.equal(shown[0].type, "label");
assert.equal(shown[0].text, "Kuat Sector");
assert.equal(shown[1].id, "calc:Kuat Sector");
assert.equal(shown[1].type, "item");
assert.equal(shown[1].command, undefined, "the command stays in Lua");
assert.equal(shown[2].text, "Kuat · info");
empty.dispatch("contextmenu", { clientX: 5, clientY: 6, preventDefault: () => menuPrevented++ });
assert.equal(menus.length, 1, "a system with no menu opens none");
assert.equal(menuPrevented, 2);
// UI-17: a long press (touch) and the ContextMenu key open the same menu.
kuat.dispatch("touchstart", { touches: [{ clientX: 7, clientY: 8 }], target: kuat });
timers.splice(0).forEach(fn => fn());
assert.equal(menus.length, 2, "a long press opens the sector's menu");
assert.equal(menus[1].items[1].id, "calc:Kuat Sector");
assert.equal(menus[1].event.clientX, 7);
let lifted = false;
kuat.dispatch("touchend", { preventDefault: () => { lifted = true; } });
assert.ok(lifted, "the lift after a long press does not also click the sector");
kuat.getBoundingClientRect = () => ({ left: 10, bottom: 20 });
kuat.dispatch("keydown", { key: "ContextMenu", preventDefault() {} });
assert.equal(menus.length, 3, "the keyboard opens it under the sector");
assert.equal(kuat.getAttribute("data-menu"), "", "a sector with a menu keeps its long press from the tip");
onMessage({ event: "galaxy", systems: { 1: { name: "Hidden Base", label: "Hidden Base", x: 1, y: 2, manual: true, color: "#AAAAAA",
  menu: { 1: { id: "calc:Hidden Base", text: "Calculate route" }, 2: { id: "delete:Hidden Base", text: "Delete marker" } } } } });
const marker = elements.get("galaxy-chart").children[0];
assert.equal(marker.dataset.manual, "true");
marker.click();
assert.match(elements.get("sector-detail").textContent, /Hidden Base · X 1 · Y 2 · Local marker/);
marker.dispatch("contextmenu", { clientX: 1, clientY: 1, preventDefault() {} });
assert.equal(JSON.parse(JSON.stringify(menus[menus.length - 1].items))[2].text, "Delete marker");
assert.equal(kuat.dataset.manual, "false");
console.log("PASS: galaxy systems show government colour, the current planet and a calculate/showplanet menu");
onMessage({ event: "target", target: { status: "locked-by-server", name: "Raider", distance: 1, bearing: 0, elevation: 0, dx: 1, dy: 0, dz: 0 } });
assert.equal(elements.get("target-status").textContent, "locked-by-server", "an unknown status is shown as-is");
onMessage({ event: "position", scanState: "failed" });
assert.match(elements.get("notice").textContent, /fail to work the controls/, "NAV-03 control failure notice");
onMessage({ event: "position", scanState: "awaiting-origin" });
assert.match(elements.get("notice").textContent, /establish position/);
console.log("PASS: room, galaxy and target fallbacks render readable text");

// NAV-05/07: HYPER key and chaff badge; NAV-06: Lua switches the tab.
posted.length = 0;
onMessage({ event: "flight", hyperReady: true, chaff: true });
assert.equal(elements.get("hyper").disabled, false);
assert.ok(elements.get("hyper").classes.has("ready"));
assert.equal(elements.get("chaff").hidden, false);
elements.get("hyper").click();
assert.deepEqual(posted, ["hyper"]);
onMessage({ event: "flight", hyperReady: false, chaff: false });
assert.equal(elements.get("hyper").disabled, true);
assert.ok(!elements.get("hyper").classes.has("ready"));
assert.equal(elements.get("chaff").hidden, true);
onMessage({ event: "tab", name: "map" });
assert.equal(elements.get("map").hidden, false);
assert.equal(elements.get("system").hidden, true);
onMessage({ event: "tab", name: "cargo" });
assert.equal(elements.get("map").hidden, false, "unknown tab names are ignored");
onMessage({ event: "tab", name: "system" });
assert.equal(elements.get("system").hidden, false);
console.log("PASS: HYPER, chaff badge and tab switching from Lua");

// I18N-02: a new language redraws what Lua told the page, in that language.
onMessage({ event: "room" });
onMessage({ event: "position", scanState: "failed" });
onMessage({ event: "target", target: { status: "sent", name: "Raider", distance: 3, bearing: 10, elevation: 5, dx: 1, dy: 2, dz: 3 } });
onMessage({ event: "i18n", lang: "pt-BR", strings: locale.strings("pt-BR") });
assert.equal(elements.get("room").textContent, "Aguardando dados da sala");
assert.match(elements.get("notice").textContent, /não consegue operar os controles/);
assert.equal(elements.get("target-status").textContent, "Mira enviada · sem confirmação");
assert.match(elements.get("target-geo").textContent, /^Distância 3 · Rumo 10° · Elevação 5°/);
assert.ok(markers.some(([text]) => text === "VOCÊ"), "the radar redraws its own label");
onMessage({ event: "disconnected" });
assert.equal(elements.get("notice").textContent, "Conecte-se ao jogo para escanear.");
console.log("PASS: the i18n event relabels room, notice, target and radar");
