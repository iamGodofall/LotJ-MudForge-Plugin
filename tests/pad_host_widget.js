// UI-16 · LotjPads in the deck page (src/adapters/ui/lotj-pad-host.lua): a pad
// opens as a panel with its page in a srcdoc iframe, drags by its grip (inside
// the iframe, over postMessage), resizes from the corner, stays inside the
// deck, comes to the front on a click and reports where it was left.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const PADS = "src/adapters/ui/lotj-pad-host.lua";
const plain = v => JSON.parse(JSON.stringify(v));

function deckPage() {
  const env = sandbox("<div></div>");
  const listeners = {};
  env.window = {
    innerWidth: 1200, innerHeight: 800,
    addEventListener: (type, fn) => (listeners[type] = listeners[type] || []).push(fn),
  };
  env.LotjUi = { send: (event, data) => env.posted.push([event, plain(data)]) };
  env.menus = [];
  env.mudforge.showMenu = (items, x, y) => env.menus.push(plain({ items, x, y }));
  widgetScript.run(PADS, env);
  env.fire = (type, event) => (listeners[type] || []).forEach(fn => fn(event));
  env.box = name => env.document.body.children.find(el => el.getAttribute("data-pad") === name);
  return env;
}

const PAGE = '<!doctype html><html lang="en"><head><meta charset="utf-8"></head><body><div class="head" data-grip></div></body></html>';

// Open: the pad's page in a srcdoc iframe with the shim first, at its rect, on top.
const env = deckPage();
const { LotjPads, posted } = env;
LotjPads.receive({ event: "pad", op: "open", pad: "lotj-datapad", title: "DATAPAD", html: PAGE, rect: { x: 40, y: 60, w: 600, h: 470 } });
const box = env.box("lotj-datapad");
const [frame, corner] = box.children;
assert.equal(box.hidden, false);
assert.equal(box.className, "lotj-pad");
assert.deepEqual([box.style.left, box.style.top, box.style.width, box.style.height], ["40px", "60px", "600px", "470px"]);
assert.equal(frame.getAttribute("title"), "DATAPAD");
assert.ok(frame.srcdoc.startsWith('<!doctype html><html lang="en"><head><script>(function shim(win, doc, name)'),
  "the shim runs first, right after <head>");
assert.ok(frame.srcdoc.includes(')(window,document,"lotj-datapad");<\/script><meta charset="utf-8">'));
assert.ok(LotjPads.inject("<p>x</p>", "p").startsWith("<script>("), "a page without <head>: the shim goes first");
const z0 = Number(box.style.zIndex);
assert.ok(z0 > 31, "an opened pad comes to the front");
console.log("PASS: a pad opens as a deck panel with its page in an iframe");

// The pad's page talks through postMessage: only its own iframe is heard.
const win = { posts: [], postMessage(message, origin) { this.posts.push([plain(message), origin]); } };
frame.contentWindow = win;
const from = (data, source = win) => env.fire("message", { source, data });
from({ lotjPad: "lotj-datapad", kind: "send", data: { event: "ready", data: { a: 1 } } });
from({ lotjPad: "lotj-datapad", kind: "send", data: { event: "x" } });
from({ lotjPad: "lotj-datapad", kind: "send" });
assert.deepEqual(posted.splice(0), [
  ["pad", { pad: "lotj-datapad", kind: "send", event: "ready", data: { a: 1 } }],
  ["pad", { pad: "lotj-datapad", kind: "send", event: "x", data: {} }],
  ["pad", { pad: "lotj-datapad", kind: "send", data: {} }],
]);
from({ lotjPad: "lotj-datapad", kind: "send", data: { event: "spoof" } }, {});
from({ lotjPad: "nope", kind: "send" });
from(null);
from({ kind: "send" });
assert.deepEqual(posted.splice(0), [], "other windows, unknown pads and stray messages are ignored");
LotjPads.receive({ op: "post", pad: "lotj-datapad", message: { event: "slot", slot: 2 } });
assert.deepEqual(win.posts.splice(0), [[{ lotjPad: "lotj-datapad", message: { event: "slot", slot: 2 } }, "*"]]);
console.log("PASS: a pad's page and Lua talk through the deck");

// Front: a press in the pad's page or on its panel raises it over the others.
LotjPads.receive({ op: "open", pad: "lotj-holocron", html: PAGE, rect: { x: 100, y: 100, w: 300, h: 300 } });
const other = env.box("lotj-holocron");
assert.ok(Number(other.style.zIndex) > Number(box.style.zIndex), "the last opened is on top");
from({ lotjPad: "lotj-datapad", kind: "front" });
assert.ok(Number(box.style.zIndex) > Number(other.style.zIndex), "a click in the datapad brings it to the front");
other.dispatch("pointerdown");
assert.ok(Number(other.style.zIndex) > Number(box.style.zIndex), "a press on the panel itself too");
const char = env.document.createElement("div");
char.style = {};
LotjPads.raise(char);
assert.ok(Number(char.style.zIndex) > Number(other.style.zIndex), "one stack with the deck's CHARACTER panel");
console.log("PASS: a click brings a pad to the front");

// Drag: freeform by the deltas the grip sends, inside the deck, under the top bar.
from({ lotjPad: "lotj-datapad", kind: "move", data: { dx: 30, dy: 10 } });
assert.deepEqual([box.style.left, box.style.top], ["70px", "70px"]);
from({ lotjPad: "lotj-datapad", kind: "move", data: { dx: "x" } });
assert.deepEqual([box.style.left, box.style.top], ["70px", "70px"]);
from({ lotjPad: "lotj-datapad", kind: "move", data: { dx: -5000, dy: -5000 } });
assert.deepEqual([box.style.left, box.style.top], ["0px", "32px"], "never off the left edge, never over the top bar");
from({ lotjPad: "lotj-datapad", kind: "move", data: { dx: 9000, dy: 9000 } });
assert.deepEqual([box.style.left, box.style.top], ["600px", "330px"], "never off the right or bottom edge");
from({ lotjPad: "lotj-datapad", kind: "drop" });
assert.deepEqual(posted.splice(0), [["pad", { pad: "lotj-datapad", kind: "rect", rect: { x: 600, y: 330, w: 600, h: 470 } }]],
  "the place is saved when the drag ends");
console.log("PASS: a pad drags freeform and stays inside the deck");

// Resize from the corner: pointer capture keeps it over the iframe; never past the deck.
let captured = null;
corner.setPointerCapture = id => { captured = id; };
corner.dispatch("pointermove", { screenX: 1, screenY: 1 });
corner.dispatch("pointerdown", { screenX: 500, screenY: 500, pointerId: 7 });
assert.equal(captured, 7);
assert.ok(env.document.body.classList.contains("pad-resizing"), "the iframes let the pointer through while resizing");
corner.dispatch("pointermove", { screenX: 450, screenY: 400 });
assert.deepEqual([box.style.width, box.style.height], ["550px", "370px"]);
corner.dispatch("pointermove", { screenX: 9000, screenY: 9000 });
assert.deepEqual([box.style.width, box.style.height], ["600px", "470px"], "no wider or taller than the deck left of / under it");
corner.dispatch("pointermove", { screenX: -9000, screenY: -9000 });
assert.deepEqual([box.style.width, box.style.height], ["220px", "140px"], "a minimum size");
corner.dispatch("pointerup");
corner.dispatch("pointercancel");
assert.ok(!env.document.body.classList.contains("pad-resizing"));
assert.deepEqual(posted.splice(0), [["pad", { pad: "lotj-datapad", kind: "rect", rect: { x: 600, y: 330, w: 220, h: 140 } }]],
  "the size is saved once the resize ends");
delete corner.setPointerCapture;
corner.dispatch("pointerdown", { screenX: 0, screenY: 0 });
corner.dispatch("pointercancel");
posted.splice(0);
console.log("PASS: a pad resizes from its corner");

// A smaller window: the pads come back inside it. Hide, reopen, missing rect.
env.window.innerWidth = 500;
env.window.innerHeight = 400;
env.fire("resize");
assert.deepEqual([box.style.left, box.style.top], ["280px", "260px"]);
LotjPads.receive({ op: "hide", pad: "lotj-datapad" });
assert.equal(box.hidden, true);
LotjPads.receive({ op: "open", pad: "lotj-datapad" });
assert.equal(box.hidden, false);
assert.equal(frame.srcdoc.includes("lotj-datapad"), true, "a reopen without a page keeps the page");
assert.deepEqual([box.style.left, box.style.top, box.style.width, box.style.height], ["0px", "32px", "220px", "140px"]);
// A phone: the narrow CSS draws the pad wider than its rect; it still ends at the deck's edge.
env.window.innerWidth = 375;
box.offsetWidth = 375;
from({ lotjPad: "lotj-datapad", kind: "move", data: { dx: 13, dy: 0 } });
assert.equal(box.style.left, "0px", "full width on a phone: never past the right edge");
box.offsetWidth = 100;
from({ lotjPad: "lotj-datapad", kind: "move", data: { dx: 13, dy: 0 } });
assert.equal(box.style.left, "13px", "a box no wider than its rect keeps its place");
from({ lotjPad: "lotj-datapad", kind: "move", data: { dx: -13, dy: 0 } });
delete box.offsetWidth;
env.window.innerWidth = 500;
LotjPads.receive({ op: "hide", pad: "nope" });
LotjPads.receive({ op: "post", pad: "lotj-holocron", message: {} });
LotjPads.receive({ op: "other", pad: "lotj-datapad" });
console.log("PASS: pads stay inside a smaller deck; hide and reopen");

// A pad's menu opens at its place in the deck; its ids come back as pad:<name>:<id>.
from({ lotjPad: "lotj-datapad", kind: "menu", data: { items: [{ type: "label", text: "T" }, { type: "item", id: "go", text: "Go" }], x: 5, y: 6 } });
from({ lotjPad: "lotj-datapad", kind: "menu", data: {} });
assert.deepEqual(env.menus, [
  { items: [{ type: "label", text: "T" }, { type: "item", id: "pad:lotj-datapad:go", text: "Go" }], x: 5, y: 38 },
  { items: [], x: 0, y: 32 },
]);
console.log("PASS: a pad's menu opens over its place");

// The shim inside the pad's page: window.mudforge over postMessage, and the grip drag.
function padPage() {
  const out = [], winListeners = {}, docListeners = {};
  const parent = { postMessage: (message, origin) => out.push([plain(message), origin]) };
  const w = { parent, addEventListener: (type, fn) => (winListeners[type] = fn) };
  const d = { addEventListener: (type, fn, capture) => { assert.equal(capture, true); docListeners[type] = fn; } };
  LotjPads.shim(w, d, "lotj-comms");
  return { out, w, parent, win: winListeners, doc: docListeners };
}
const pad = padPage();
const mf = pad.w.mudforge;
assert.equal(mf.send("ready", { widget: "lotj-comms" }), true);
assert.equal(mf.send("tabClick"), true);
assert.equal(mf.send(""), false);
assert.equal(mf.send("grip", { dx: 1 }), true, "the old Lua grip is dropped: the deck drags the pad");
assert.deepEqual(pad.out.splice(0), [
  [{ lotjPad: "lotj-comms", kind: "send", data: { event: "ready", data: { widget: "lotj-comms" } } }, "*"],
  [{ lotjPad: "lotj-comms", kind: "send", data: { event: "tabClick", data: {} } }, "*"],
]);
assert.equal(mf.escapeHTML(`<a href="x">'&`), "&lt;a href=&quot;x&quot;&gt;&#39;&amp;");
assert.equal(mf.escapeHTML(null), "");
assert.equal(mf.escapeHTML(undefined), "");
assert.equal(mf.showMenu("x"), false);
assert.equal(mf.showMenu([{ type: "item", id: "a" }], { clientX: 5, clientY: 6 }), true);
assert.equal(mf.showMenu([], 7, 8), true);
assert.equal(mf.showMenu([]), true);
assert.deepEqual(pad.out.splice(0).map(m => m[0].data), [
  { items: [{ type: "item", id: "a" }], x: 5, y: 6 }, { items: [], x: 7, y: 8 }, { items: [], x: 0, y: 0 }]);
assert.equal(mf.setAppearance({}), false);
assert.equal(mf.setBorder({}), false);
assert.equal(mf.onProperty("x", () => {}), false);
const got = [];
pad.win.message({ source: pad.parent, data: { lotjPad: "lotj-comms", message: { event: "x" } } });
mf.onMessage(m => got.push(m));
pad.win.message({ source: pad.parent, data: { lotjPad: "lotj-comms", message: { event: "chat" } } });
pad.win.message({ source: {}, data: { lotjPad: "lotj-comms", message: { event: "spoof" } } });
pad.win.message({ source: pad.parent, data: { lotjPad: "other", message: {} } });
pad.win.message({ source: pad.parent, data: null });
assert.deepEqual(got, [{ event: "chat" }], "only the deck's messages for this pad");
mf.onMessage("not a function");
pad.win.message({ source: pad.parent, data: { lotjPad: "lotj-comms", message: { event: "late" } } });
assert.equal(got.length, 1);

const el = (grip, button, capture) => ({
  closest: sel => (sel.includes("data-grip") ? (grip ? {} : null) : (button ? {} : null)),
  setPointerCapture: capture,
});
let prevented = 0, caught = null;
const press = (target, x, y) => pad.doc.pointerdown({ target, screenX: x, screenY: y, pointerId: 3, preventDefault: () => prevented++ });
press(null, 0, 0);
press({}, 0, 0);
press(el(false, false), 0, 0);
press(el(true, true), 0, 0);
pad.doc.pointermove({ screenX: 50, screenY: 50 });
assert.deepEqual(pad.out.splice(0).map(m => m[0].kind), ["front", "front", "front", "front"],
  "a press anywhere raises the pad; a key on the grip is not a drag");
assert.equal(prevented, 0);
press(el(true, false, id => { caught = id; }), 100, 200);
assert.equal(caught, 3);
pad.doc.pointermove({ screenX: 110, screenY: 195 });
pad.doc.pointermove({ screenX: 110, screenY: 195 });
pad.doc.pointerup({});
pad.doc.pointerup({});
press(el(true, false), 0, 0);
pad.doc.pointercancel({});
assert.equal(prevented, 2);
assert.deepEqual(pad.out.splice(0).map(m => m[0]), [
  { lotjPad: "lotj-comms", kind: "front", data: {} },
  { lotjPad: "lotj-comms", kind: "move", data: { dx: 10, dy: -5 } },
  { lotjPad: "lotj-comms", kind: "drop", data: {} },
  { lotjPad: "lotj-comms", kind: "front", data: {} },
  { lotjPad: "lotj-comms", kind: "drop", data: {} },
], "the grip drags by screen deltas (the iframe moves under the pointer) and drops once");
console.log("PASS: the shim gives a pad's page mudforge over postMessage and its grip drag");

// UI-17 (live 2026-12-06): a rotation squashes a pad into the small window; the
// window coming back gives it the size the player chose, not the squashed one.
{
  const turn = deckPage();
  turn.LotjPads.receive({ event: "pad", op: "open", pad: "lotj-datapad", title: "DATAPAD", html: PAGE, rect: { x: 0, y: 40, w: 600, h: 470 } });
  const pad = turn.box("lotj-datapad");
  const size = () => [pad.style.width, pad.style.height];
  turn.window.innerWidth = 740;
  turn.window.innerHeight = 360;
  turn.fire("resize");
  assert.deepEqual(size(), ["600px", "328px"], "landscape: squashed under the top bar");
  turn.window.innerWidth = 1200;
  turn.window.innerHeight = 800;
  turn.fire("resize");
  assert.deepEqual(size(), ["600px", "470px"], "portrait again: the chosen size is back");
  // A corner resize is the new chosen size.
  const corner = pad.children[1];
  corner.dispatch("pointerdown", { screenX: 600, screenY: 510, pointerId: 1 });
  corner.dispatch("pointermove", { screenX: 500, screenY: 410 });
  corner.dispatch("pointerup");
  turn.window.innerHeight = 300;
  turn.fire("resize");
  turn.window.innerHeight = 800;
  turn.fire("resize");
  assert.deepEqual(size(), ["500px", "370px"], "the last corner resize is what comes back");
  console.log("PASS: a pad gets its chosen size back after a rotation");
}
