// SETTINGS pad page script (UI-12) on top of the UI kit script: every switch
// is a row the player toggles, with its tip; RESTORE DEFAULTS and the note.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");
const locale = require("./support/locale.js");

const LUA = "src/adapters/ui/lotj-settings-pad.lua";
const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
const env = locale.install(sandbox(body));
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
widgetScript.run(LUA, env);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);

assert.deepEqual(take(), [["ready", {}]]);
console.log("PASS: the pad says ready once");

const view = (extra) => Object.assign({ event: "view", tab: "general", tabs: [{ id: "general", label: "GENERAL" }],
  general: [
    { key: "auto_radar", name: "AUTO RADAR", label: "radar by itself", tip: "Scan the radar.", on: true, default: true },
    { key: "aurebesh", name: "AUREBESH", label: "key labels in Aurebesh", tip: "Aurebesh too.", on: false, default: true },
  ], changed: 1, note: false }, extra);
env.receive(view());
const rows = $("rows").children;
assert.equal(rows.length, 2);
assert.equal(rows[0].getAttribute("role"), "switch");
assert.equal(rows[0].getAttribute("aria-checked"), "true");
assert.equal(rows[0].getAttribute("data-tip"), "Scan the radar.");
assert.equal(rows[0].className, "set on");
assert.equal(rows[1].className, "set moved", "off and away from its default");
assert.deepEqual(rows[1].children.map(c => c.textContent), ["AUREBESH", "key labels in Aurebesh", "OFF"]);
assert.equal(rows[0].children[2].textContent, "ON");
assert.deepEqual($("tabs").children.map(t => [t.textContent, t.className, t.getAttribute("aria-selected")]),
  [["GENERAL", "tab active", "true"]]);
assert.equal($("changed").textContent, "1");
assert.equal($("readout").textContent, "");
assert.equal($("reset").disabled, false);
rows[1].click();
$("reset").click();
assert.deepEqual(take(), [["toggle", { key: "aurebesh" }], ["reset", {}]]);
console.log("PASS: every switch is a row with its tip; a click toggles it; RESTORE DEFAULTS resets");

env.receive(view({ changed: 0, note: "2 switches back to their defaults." }));
assert.equal($("readout").textContent, "2 switches back to their defaults.");
assert.equal($("reset").disabled, true, "nothing to restore");
env.receive({ event: "other" });
env.receive(null);
assert.equal($("rows").children.length, 2, "other messages change nothing");
console.log("PASS: the note shows and RESTORE DEFAULTS waits for a change");

env.LotjI18n.set("pt-BR");
assert.deepEqual(take(), [["ready", {}]], "a new language asks for the view again");
console.log("PASS: a language change redraws");
