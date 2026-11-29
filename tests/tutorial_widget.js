// Tutorial page script (ONB-01) on top of the UI kit script (UI-02): a step
// renders with its buttons, and the navigation keys post the right luamsg.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const LUA = "src/adapters/ui/lotj-tutorial.lua";
const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
const env = sandbox(body);
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
widgetScript.run(LUA, env);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);

assert.deepEqual(take(), [["ready", {}]]);
console.log("PASS: the page says ready once");

env.receive({ event: "step", step: { index: 1, total: 3, id: "welcome", title: "BEM-VINDO", body: "Olá",
  first: true, last: false, actions: [] } });
assert.equal($("count").textContent, "1/3");
assert.equal($("title").textContent, "BEM-VINDO");
assert.equal($("text").textContent, "Olá");
assert.deepEqual($("dots").children.map(d => d.className), ["dot on", "dot", "dot"]);
assert.equal($("prev").disabled, true);
assert.equal($("next").textContent, "COMEÇAR →");
assert.equal($("finish").hidden, true);
assert.equal($("skip").hidden, false);
$("next").click();
$("skip").click();
assert.deepEqual(take(), [["next", {}], ["skip", {}]]);
console.log("PASS: the welcome step starts or skips");

env.receive({ event: "step", step: { index: 2, total: 3, id: "look", title: "OLHE", body: "b", first: false, last: false,
  actions: [{ label: "LOOK", kind: "send", tried: true }, { label: "EXITS", kind: "send", tried: false }] } });
assert.deepEqual($("actions").children.map(b => b.textContent), ["LOOK", "EXITS"]);
assert.equal($("actions").children[0].className, "soft done");
assert.equal($("actions").children[1].className, "soft");
assert.equal($("next").textContent, "PRÓXIMO →");
$("actions").children[1].click();
$("prev").click();
assert.deepEqual(take(), [["act", { index: 2 }], ["prev", {}]]);
console.log("PASS: step buttons and Previous");

env.receive({ event: "step", step: { index: 3, total: 3, id: "farewell", title: "FIM", body: "c", first: false, last: true, actions: [] } });
assert.equal($("next").hidden, true);
assert.equal($("finish").hidden, false);
assert.equal($("skip").hidden, true);
$("finish").click();
assert.deepEqual(take(), [["finish", {}]]);
console.log("PASS: the last step finishes");

env.receive({ event: "offline" });
assert.equal($("readout").textContent, "SEM CONEXÃO · nada enviado");
assert.ok($("readout").classList.contains("warn"));
env.receive({ event: "other" });
env.receive(null);
env.receive({ event: "theme", vars: { ph: "#ff5a45" } });
assert.equal(document.documentElement.style.props["--ph"], "#ff5a45");
console.log("PASS: offline and other replies");
