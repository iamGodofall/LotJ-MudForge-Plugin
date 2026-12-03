// Opponent panel page script (HUD-04): the view Lua sends sets the name, the
// percentage, the bar width and band, and the empty state.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const locale = require("./support/locale.js");

const LUA = "src/adapters/ui/lotj-opponent.lua";
function element() {
  return { textContent: "", className: "", style: {}, attributes: {}, setAttribute(n, v) { this.attributes[n] = v; } };
}
const elements = new Map(["opponent-name", "opponent-pct", "opponent-bar", "opponent-fill"].map(id => [id, element()]));
const get = id => elements.get(id);
const posted = [];
let onMessage;
widgetScript.run(LUA, {
  LotjI18n: locale.i18n(),
  document: { getElementById: id => elements.get(id) },
  mudforge: { send: (event, data) => posted.push([event, data]), onMessage: fn => { onMessage = fn; } },
});
assert.deepEqual(JSON.parse(JSON.stringify(posted)), [["ready", { widget: "lotj-opponent" }]]);

onMessage({ event: "opponent", view: { visible: true, name: "a stormtrooper", pct: 42, band: "mid" } });
assert.equal(get("opponent-name").textContent, "a stormtrooper");
assert.equal(get("opponent-pct").textContent, "42%");
assert.equal(get("opponent-fill").style.width, "42%");
assert.equal(get("opponent-fill").className, "mid");
assert.equal(get("opponent-bar").attributes["aria-valuenow"], "42");

onMessage({ event: "opponent", view: { visible: false } });
assert.equal(get("opponent-name").textContent, "No opponent");
assert.equal(get("opponent-pct").textContent, "");
assert.equal(get("opponent-fill").style.width, "0%");
assert.equal(get("opponent-fill").className, "");
assert.equal(get("opponent-bar").attributes["aria-valuenow"], "0");

onMessage(null);
onMessage({ event: "other" });
onMessage({ event: "opponent" });
assert.equal(get("opponent-name").textContent, "No opponent", "bad messages change nothing");
console.log("PASS: opponent panel draws the name, the bar band and the empty state");

// I18N-02: the empty state follows the language; a shown opponent stays.
onMessage({ event: "i18n", lang: "pt-BR", strings: locale.strings("pt-BR") });
assert.equal(get("opponent-name").textContent, "Nenhum oponente");
onMessage({ event: "opponent", view: { visible: true, name: "a stormtrooper", pct: 42, band: "mid" } });
onMessage({ event: "i18n", lang: "en", strings: locale.strings("en") });
assert.equal(get("opponent-name").textContent, "a stormtrooper");
onMessage({ event: "opponent", view: { visible: false } });
console.log("PASS: the opponent panel relabels on a language change");

// Lua lists can arrive as {"1":..,"2":..}; the page normalises them first.
onMessage({ event: "unknown", list: { "1": 1, "2": { "1": "a" }, "3": null }, holes: [null, 1], map: { "1": 1, "3": 3 } });
