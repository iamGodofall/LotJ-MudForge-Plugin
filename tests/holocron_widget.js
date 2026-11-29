// Holocron page script (ONB-03) on top of the UI kit script (UI-02): category,
// topic and see-also clicks post the right luamsg, and Lua replies render.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const LUA = "src/adapters/ui/lotj-holocron.lua";
const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
const env = sandbox(body);
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
widgetScript.run(LUA, env);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);
const texts = box => box.children.map(c => c.textContent);

assert.deepEqual(take(), [["ready", {}]]);
console.log("PASS: the page says ready once");

env.receive({ event: "categories", current: 1, list: [
  { index: 1, title: "PILOTO", group: "NAVE", count: 2 },
  { index: 2, title: "ARMAS", group: "NAVE", count: 1 },
  { index: 3, title: "GERAL", group: "GUIAS", count: 4 },
] });
assert.deepEqual(texts($("categories")), ["NAVE", "PILOTO · 2", "ARMAS · 1", "GUIAS", "GERAL · 4"]);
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
console.log("PASS: detail, see-also, HELP NO JOGO and PÁGINA OFICIAL");

env.receive({ event: "topic", detail: { index: 7, topic: "NEWBIE", categoryTitle: "GERAL", url: "u", seeAlso: [] } });
assert.deepEqual(texts($("see")), ["nenhum"]);
env.receive({ event: "topic", detail: false });
assert.equal($("d-title").textContent, "ESCOLHA UM TÓPICO");
assert.equal($("help").disabled, true);
assert.equal($("page").disabled, true);
console.log("PASS: no see-also and no topic");

env.receive({ event: "sent", command: "help rules" });
assert.equal($("readout").textContent, "ENVIADO · help rules");
env.receive({ event: "offline" });
assert.equal($("readout").textContent, "SEM CONEXÃO · nada enviado");
assert.ok($("readout").classList.contains("warn"));
env.receive({ event: "linked", topic: "RULES" });
assert.equal($("readout").textContent, "LINK NO TERMINAL · RULES");
assert.ok(!$("readout").classList.contains("warn"));
env.receive({ event: "other" });
env.receive(null);
env.receive({ event: "theme", vars: { ph: "#ff5a45" } });
assert.equal(document.documentElement.style.props["--ph"], "#ff5a45");
console.log("PASS: sent, offline and link replies");
