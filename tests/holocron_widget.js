// Holocron page script (ONB-03) on top of the UI kit script (UI-02): category,
// topic and see-also clicks post the right luamsg, and Lua replies render.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");
const locale = require("./support/locale.js");

const LUA = "src/adapters/ui/lotj-holocron.lua";
const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
const env = locale.install(sandbox(body));
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
widgetScript.run(LUA, env);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);
const texts = box => box.children.map(c => c.textContent);

assert.deepEqual(take(), [["ready", {}]]);
console.log("PASS: the page says ready once");

env.receive({ event: "categories", current: 1, list: [
  { index: 1, title: "PILOT", group: "SHIP", count: 2 },
  { index: 2, title: "WEAPONS", group: "SHIP", count: 1 },
  { index: 3, title: "GENERAL", group: "GUIDES", count: 4 },
] });
assert.deepEqual(texts($("categories")), ["SHIP", "PILOT · 2", "WEAPONS · 1", "GUIDES", "GENERAL · 4"]);
assert.equal($("categories").children[1].getAttribute("aria-selected"), "true");
$("categories").children[4].click();
assert.deepEqual(take(), [["category", { index: 3 }]]);
console.log("PASS: categories render under their groups and ask Lua to open one");

env.receive({ event: "category", index: 3, topics: [{ index: 7, topic: "NEWBIE" }, { index: 8, topic: "RULES" }] });
assert.deepEqual(texts($("topics")), ["NEWBIE", "RULES"]);
assert.equal($("categories").children[4].getAttribute("aria-selected"), "true");
assert.equal($("categories").children[1].getAttribute("aria-selected"), "false");
$("topics").children[1].click();
assert.deepEqual(take(), [["topic", { index: 8 }]]);
console.log("PASS: topics render and ask Lua to open one");

env.receive({ event: "topic", detail: { index: 8, topic: "RULES", categoryTitle: "GERAL",
  url: "https://www.legendsofthejedi.com/help?topic=RULES", seeAlso: [{ index: 7, topic: "NEWBIE" }] } });
assert.equal($("d-title").textContent, "RULES");
assert.equal($("d-cat").textContent, "GERAL");
assert.equal($("where").textContent, "GERAL · RULES");
assert.equal($("help").disabled, false);
assert.equal($("topics").children[1].getAttribute("aria-selected"), "true");
assert.deepEqual(texts($("see")), ["NEWBIE"]);
$("see").children[0].click();
$("help").click();
$("page").click();
assert.deepEqual(take(), [["topic", { index: 7 }], ["help", {}], ["page", {}]]);
console.log("PASS: detail, see-also, IN-GAME HELP and OFFICIAL PAGE");

env.receive({ event: "topic", detail: { index: 7, topic: "NEWBIE", categoryTitle: "GERAL", url: "u", seeAlso: [] } });
assert.deepEqual(texts($("see")), ["none"]);
env.receive({ event: "topic", detail: false });
assert.equal($("d-title").textContent, "PICK A TOPIC");
assert.equal($("help").disabled, true);
assert.equal($("page").disabled, true);
console.log("PASS: no see-also and no topic");

env.receive({ event: "sent", command: "help rules" });
assert.equal($("readout").textContent, "SENT · help rules");
env.receive({ event: "offline" });
assert.equal($("readout").textContent, "OFFLINE · nothing sent");
assert.ok($("readout").classList.contains("warn"));
env.receive({ event: "linked", topic: "RULES" });
assert.equal($("readout").textContent, "LINK IN THE RP LOG · RULES");
assert.ok(!$("readout").classList.contains("warn"));
env.receive({ event: "other" });
env.receive(null);
env.receive({ event: "theme", vars: { ph: "#ff5a45" } });
assert.equal(document.documentElement.style.props["--ph"], "#ff5a45");
console.log("PASS: sent, offline and link replies");

// pt-BR (I18N-02): the chrome relabels and Lua is asked for the lists again.
take();
env.receive({ event: "i18n", lang: "pt-BR", strings: locale.strings("pt-BR") });
assert.deepEqual(take(), [["ready", {}]], "a new language asks Lua to send the lists again");
assert.equal($("help").textContent, "AJUDA NO JOGO");
assert.equal($("topics").getAttribute("aria-label"), "Tópicos");
env.receive({ event: "topic", detail: false });
assert.equal($("d-title").textContent, "ESCOLHA UM TÓPICO");
env.receive({ event: "linked", topic: "RULES" });
assert.equal($("readout").textContent, "LINK NO REGISTRO RP · RULES");
console.log("PASS: pt-BR chrome and replies");
