// Status bar page script (HUD-01/SHIP-01): every message the Lua side sends
// updates the right element, and partial or zero values never break it.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const locale = require("./support/locale.js");

const LUA = "src/adapters/ui/lotj-status-bar.lua";
const source = fs.readFileSync(LUA, "utf8");

function element() {
  const classes = new Set();
  return {
    textContent: "", className: "", style: {},
    classList: { add: name => classes.add(name), remove: name => classes.delete(name), has: name => classes.has(name) },
  };
}
const elements = new Map([...source.matchAll(/\bid="([^"]+)"/g)].map(match => [match[1], element()]));
const get = id => elements.get(id);
const posted = [];
let onMessage;
widgetScript.run(LUA, {
  Math, LotjI18n: locale.i18n(),
  document: { getElementById: id => elements.get(id) },
  mudforge: { send: (event, data) => posted.push([event, data]), onMessage: listener => { onMessage = listener; } },
});
assert.deepEqual(JSON.parse(JSON.stringify(posted)), [["ready", { widget: "lotj-status-bar" }]]);

// Vitals (HUD-01): the page draws the view the Lua side built.
onMessage({ event: "vitals", view: { hp: { text: "30/60", pct: 50 }, move: { text: "120/100", pct: 100 },
  force: { text: "5/10", pct: 50 }, wimpyPct: 25 } });
assert.equal(get("hp-fill").style.width, "50%");
assert.equal(get("hp-text").textContent, "30/60");
assert.equal(get("wimpy-tick").style.left, "25%");
assert.equal(get("wimpy-tick").style.opacity, "1");
assert.equal(get("mv-fill").style.width, "100%");
assert.equal(get("mv-text").textContent, "120/100");
assert.equal(get("gauge-force").style.display, "flex");
assert.equal(get("force-fill").style.width, "50%");
assert.equal(get("force-text").textContent, "5/10");
onMessage({ event: "vitals", view: { hp: { text: "", pct: 0 } } });
assert.equal(get("hp-fill").style.width, "0%");
assert.equal(get("mv-text").textContent, "", "missing gauge is drawn empty");
assert.equal(get("wimpy-tick").style.opacity, "0", "no wimpy hides the tick");
assert.equal(get("gauge-force").style.display, "none", "no Force pool hides the bar");
onMessage({ event: "vitals" });
console.log("PASS: vitals fill HP, MV, Force and the wimpy tick");

// Ship row (SHIP-01): gauges with numbers, speed and the pilot light from the
// HUD view; the comlink indicator is left to Char.Chat; visible=false hides it.
const view = (piloting, gauges) => ({ speed: "Sp: 75/100", speedValue: "75/100", piloting, gauges });
onMessage({ event: "shipVisible", visible: true, hud: view(true, [
  { id: "shield", text: "25/50", pct: 50 }, { id: "hull", text: "10/10", pct: 100 },
  { id: "energy", text: "N/A" }, { id: "missing", text: "x", pct: 1 }]) });
assert.ok(get("ship-row").classList.has("visible"));
assert.equal(get("shield-fill").style.width, "50%");
assert.equal(get("shield-text").textContent, "25/50");
assert.equal(get("hull-fill").style.width, "100%");
assert.equal(get("energy-fill").style.width, "0%", "N/A has an empty bar");
assert.equal(get("energy-text").textContent, "N/A");
assert.equal(get("speed-text").textContent, "Sp: 75/100");
assert.equal(get("pilot-light").className, "pilot on");
assert.equal(get("comlink-indicator").textContent, "", "piloting no longer writes the comlink");
onMessage({ event: "shipVisible", visible: true, hud: { piloting: false } });
assert.equal(get("pilot-light").className, "pilot");
assert.equal(get("speed-text").textContent, "Sp: 75/100", "no speed keeps the text");
onMessage({ event: "shipVisible", visible: true });
onMessage({ event: "shipVisible", visible: false });
assert.ok(!get("ship-row").classList.has("visible"));
console.log("PASS: ship row shows gauges, speed and the pilot light, and hides on visible=false");

// Opponent and comlink.
onMessage({ event: "enemyInfo", visible: true, enemy: { name: "a stormtrooper", pct: 42 } });
assert.ok(get("opponent-bar").classList.has("visible"));
assert.equal(get("target-name").textContent, "a stormtrooper");
assert.equal(get("target-fill").style.width, "42%");
assert.equal(get("target-pct").textContent, "42%");
onMessage({ event: "enemyInfo", visible: false });
assert.ok(!get("opponent-bar").classList.has("visible"), "no opponent hides the bar");
onMessage({ event: "enemyInfo", visible: true });
assert.ok(!get("opponent-bar").classList.has("visible"));
onMessage({ event: "comlink", channel: { active: true, name: "1234" } });
assert.equal(get("comlink-indicator").textContent, "📡 1234");
onMessage({ event: "comlink", channel: { active: true } });
assert.equal(get("comlink-indicator").textContent, "📡 ");
onMessage({ event: "comlink", channel: { active: false } });
assert.equal(get("comlink-indicator").textContent, "🔇 Muted");
assert.equal(get("comlink-indicator").className, "comlink");
onMessage({ event: "comlink" });
onMessage({ event: "unknown" });
console.log("PASS: opponent and comlink indicators follow their messages");

// Lua lists reach the page as {"1":..,"2":..,"3":..}: the ship gauges still draw.
onMessage({ event: "shipVisible", visible: true, hud: { speed: "Sp: 1/2", speedValue: "1/2", piloting: true,
  gauges: { "1": { id: "shield", text: "1/2", pct: 50 }, "2": { id: "hull", text: "2/2", pct: 100 }, "3": { id: "energy", text: "N/A" } } } });
assert.equal(get("hull-text").textContent, "2/2");
assert.equal(get("shield-fill").style.width, "50%");
onMessage({ event: "unknown", map: { "1": 1, "3": 3 } });
console.log("PASS: Lua lists sent as numbered objects are drawn as lists");

// I18N-02: the speed label and the muted comlink follow the language.
assert.equal(get("speed-text").textContent, "Sp: 1/2");
onMessage({ event: "i18n", lang: "pt-BR", strings: locale.strings("pt-BR") });
assert.equal(get("speed-text").textContent, "Vel: 1/2");
assert.equal(get("comlink-indicator").textContent, "🔇 Mudo", "the last comlink state is drawn again");
console.log("PASS: the status bar relabels on a language change");
