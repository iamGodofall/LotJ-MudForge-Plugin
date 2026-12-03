// UI kit strings (I18N-01): LotjI18n.t interpolates and picks plurals like
// src/domain/i18n.lua, fills the data-t attributes, follows the "i18n"
// message, and bindWindow reports the client's locale.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const env = sandbox('<span id="title" data-t="pad.title"></span>'
  + '<button id="close" data-t-aria="kit.close" data-t-title="kit.close"></button>'
  + '<input id="find" data-t-placeholder="pad.find">');
env.LotjStrings = {
  "pad.title": "DATAPAD", "kit.close": "Close", "pad.find": "find…",
  "pad.credits": { one: "%{count} credit", other: "%{count} credits" },
  "pad.hello": "Hello, %{ name }",
};
env.LotjLang = "en";
env.navigator = { language: "pt-BR" };
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
const { document, posted } = env;
const t = env.LotjI18n.t;

assert.equal(t("pad.hello", { name: "Kel" }), "Hello, Kel");
assert.equal(t("pad.hello"), "Hello, nil", "a missing value reads nil, as in Lua");
assert.equal(t("pad.credits", { count: 1 }), "1 credit");
assert.equal(t("pad.credits", { count: 0 }), "0 credits");
assert.equal(t("pad.credits", { count: "x" }), "x credits", "a count that is not a number picks the 0 form");
assert.equal(t("nope"), "nope", "an unknown key shows itself");
console.log("PASS: t interpolates and picks en plurals");

env.LotjUi.bindWindow();
assert.equal(document.getElementById("title").textContent, "DATAPAD");
assert.equal(document.getElementById("close").getAttribute("aria-label"), "Close");
assert.equal(document.getElementById("close").getAttribute("title"), "Close");
assert.equal(document.getElementById("find").getAttribute("placeholder"), "find…");
assert.deepEqual(posted.splice(0), [["locale", { lang: "pt-BR" }]], "the page reports the client's locale");
console.log("PASS: bindWindow fills data-t and reports the locale");

const heard = [];
env.LotjI18n.onChange(lang => heard.push(lang));
// A page hands its messages to the kit first (LotjOnMessage normalises them).
env.LotjOnMessage(message => env.LotjUi.handle(message));
env.receive({ event: "i18n", lang: "pt-BR", strings: {
  "pad.title": "DATAPAD", "kit.close": "Fechar", "pad.find": "buscar…",
  "pad.credits": { one: "%{count} crédito", other: "%{count} créditos" },
} });
assert.equal(document.documentElement.getAttribute("lang"), "pt-BR");
assert.equal(document.getElementById("close").getAttribute("aria-label"), "Fechar");
assert.equal(document.getElementById("find").getAttribute("placeholder"), "buscar…");
assert.equal(t("pad.credits", { count: 0 }), "0 crédito", "pt-BR: 0 and 1 are one");
assert.equal(t("pad.credits", { count: 2 }), "2 créditos");
assert.equal(env.LotjI18n.lang(), "pt-BR");
assert.deepEqual(heard, ["pt-BR"], "pages re-render after a language change");
assert.equal(env.LotjUi.handle({ event: "i18n" }), true, "a bare message keeps language and strings");
assert.equal(env.LotjI18n.lang(), "pt-BR");
assert.equal(t("pad.find"), "buscar…");
assert.equal(t("pad.credits", { count: 1, other: 1 }), "1 crédito");
env.LotjI18n.set("en", { "pad.odd": { other: "%{count} odd" } });
assert.equal(t("pad.odd", { count: 1 }), "1 odd", "a plural without one falls back to other");
console.log("PASS: the i18n message relabels the page");
