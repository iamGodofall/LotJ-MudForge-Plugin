// Event feed page script (HUD-02): numbers, the hurt flash, toasts and the
// terminal toggle draw what Lua sends, within their limits.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const locale = require("./support/locale.js");

const LUA = "src/adapters/ui/lotj-event-feed.lua";
const byId = new Map();
function element(id) {
  const el = {
    id, children: [], parentNode: null, className: "", textContent: "", style: {}, attributes: {}, listeners: {},
    appendChild(child) { child.parentNode = this; this.children.push(child); if (child.id) byId.set(child.id, child); },
    removeChild(child) { this.children.splice(this.children.indexOf(child), 1); child.parentNode = null; byId.delete(child.id); },
    setAttribute(name, value) { this.attributes[name] = value; },
    addEventListener(type, fn) { this.listeners[type] = fn; },
  };
  if (id) byId.set(id, el);
  return el;
}
["flash", "numbers", "toasts", "terminal-toggle"].forEach(element);
const timers = [];
let clock = 1000, onMessage;
const posted = [];
widgetScript.run(LUA, {
  LotjI18n: locale.i18n(),
  document: {
    getElementById: id => byId.get(id) || null,
    createElement: () => element(),
  },
  Date: { now: () => clock },
  setTimeout: (fn, ms) => { timers.push({ fn, ms, live: true }); return timers.length; },
  clearTimeout: handle => { if (timers[handle - 1]) timers[handle - 1].live = false; },
  mudforge: { send: (event, data) => posted.push([event, data]), onMessage: fn => { onMessage = fn; } },
});
const get = id => byId.get(id);
assert.deepEqual(JSON.parse(JSON.stringify(posted)), [["ready", { widget: "lotj-event-feed" }]]);
function runTimers(ms) {
  for (const t of timers.splice(0)) if (t.live && t.ms === ms) t.fn(); else if (t.live) timers.push(t);
}

// Numbers: tone class, text, at most 6, each removed after its rise.
onMessage({ event: "effect", effect: { type: "number", tone: "dealt", text: "42" } });
const numbers = get("numbers");
assert.equal(numbers.children.length, 1);
assert.equal(numbers.children[0].className, "num dealt");
assert.equal(numbers.children[0].textContent, "42");
for (let i = 0; i < 7; i++) onMessage({ event: "effect", effect: { type: "number", tone: "miss", text: "MISS" } });
assert.equal(numbers.children.length, 6, "no more than 6 numbers at once");
runTimers(1200);
assert.equal(numbers.children.length, 0, "numbers leave after their animation");
console.log("PASS: damage numbers draw with their tone and stay bounded");

// Flash: alternating classes restart the animation; at most one per 350 ms.
onMessage({ event: "effect", effect: { type: "flash", tone: "hurt" } });
assert.equal(get("flash").className, "hit-a");
clock += 100;
onMessage({ event: "effect", effect: { type: "flash", tone: "hurt" } });
assert.equal(get("flash").className, "hit-a", "a flash too soon is skipped");
clock += 400;
onMessage({ event: "effect", effect: { type: "flash", tone: "hurt" } });
assert.equal(get("flash").className, "hit-b");
onMessage({ event: "effect", effect: { type: "other" } });
console.log("PASS: the hurt flash restarts and is rate-limited");

// Toasts: same key updates in place with a count; at most 4; they expire.
onMessage({ event: "toast", toast: { key: 1, text: "Chaff released", tone: "system", count: 1 } });
onMessage({ event: "toast", toast: { key: 1, text: "Chaff released", tone: "system", count: 3 } });
const toasts = get("toasts");
assert.equal(toasts.children.length, 1);
assert.equal(toasts.children[0].textContent, "Chaff released \u00d73");
assert.equal(toasts.children[0].className, "toast system");
for (let key = 2; key <= 6; key++) onMessage({ event: "toast", toast: { key, text: "T" + key, tone: "system", count: 1 } });
assert.equal(toasts.children.length, 4, "no more than 4 toasts");
assert.equal(toasts.children[0].textContent, "T3");
runTimers(5000);
assert.equal(toasts.children.length, 0, "toasts expire");
console.log("PASS: toasts count repeats in place, stay bounded and expire");

// Terminal toggle: the click asks Lua; Lua's state sets the label.
get("terminal-toggle").listeners.click();
assert.deepEqual(JSON.parse(JSON.stringify(posted[1])), ["toggleTerminal", {}]);
onMessage({ event: "terminal", collapsed: true });
assert.equal(get("terminal-toggle").textContent, "Show terminal");
assert.equal(get("terminal-toggle").attributes["aria-pressed"], "true");
onMessage({ event: "terminal", collapsed: false });
assert.equal(get("terminal-toggle").textContent, "Hide terminal");
onMessage(null);
onMessage({ event: "effect" });
onMessage({ event: "toast" });
console.log("PASS: the terminal toggle sends one message and shows the state");

// I18N-02: the toggle follows the language and keeps its state.
onMessage({ event: "terminal", collapsed: true });
onMessage({ event: "i18n", lang: "pt-BR", strings: locale.strings("pt-BR") });
assert.equal(get("terminal-toggle").textContent, "Mostrar terminal");
console.log("PASS: the terminal toggle relabels on a language change");

// Lua lists can arrive as {"1":..,"2":..}; the page normalises them first.
onMessage({ event: "unknown", list: { "1": 1, "2": { "1": "a" }, "3": null }, holes: [null, 1], map: { "1": 1, "3": 3 } });
