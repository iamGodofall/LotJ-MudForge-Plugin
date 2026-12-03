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

// UI-12 colours: tabs switch; KEYS rows pick a colour or go back to the default.
env.receive(view({ tabs: [{ id: "general", label: "GENERAL" }, { id: "keys", label: "KEYS" }, { id: "text", label: "TEXT" }] }));
$("tabs").children[1].click();
assert.deepEqual(take(), [["tab", { id: "keys" }]]);
env.receive(view({ tab: "keys", changed: 1, tabs: [{ id: "general", label: "GENERAL" }, { id: "keys", label: "KEYS" }],
  keys: [{ id: "amber", name: "AMBER KEYS", value: "#FF9E1F", default: "#FF9E1F", changed: false },
    { id: "red", name: "RED KEYS", value: "#FF0000", default: "#EB2E24", changed: true }] }));
const picks = $("rows").children;
assert.equal(picks.length, 2);
assert.equal(picks[1].className, "pick moved");
const input = picks[1].children[1];
assert.equal(input.getAttribute("type"), "color");
assert.equal(input.value, "#ff0000", "colour inputs take lower case");
assert.equal(input.getAttribute("aria-label"), "RED KEYS");
assert.equal(picks[1].children[2].textContent, "#FF0000");
assert.equal(picks[0].children[3].disabled, true, "nothing to put back");
input.value = "#00ff00";
input.dispatch("change");
picks[1].children[3].click();
assert.deepEqual(take(), [["color", { group: "keys", id: "red", value: "#00ff00" }], ["colorDefault", { group: "keys", id: "red" }]]);
console.log("PASS: KEYS rows pick a colour and put back the default");

// UI-12 CHAT: each RP LOG tab is a name, a chip per channel and ✕; ADD TAB shows on this tab only.
assert.equal($("add").hidden, true, "ADD TAB belongs to CHAT");
env.receive(view({ tab: "chat", changed: 1, chatFull: false, chat: [{ id: "t1", name: "RP", label: "T1",
  channels: [{ id: "local", label: "SAY", on: true }, { id: "tell", label: "TELL", on: false }] }] }));
assert.equal($("add").hidden, false);
const chatRow = $("rows").children[0];
assert.equal(chatRow.className, "chat");
const nameBox = chatRow.children[0];
assert.equal(nameBox.value, "RP");
assert.equal(nameBox.getAttribute("placeholder"), "T1");
const chips = chatRow.children[1].children;
assert.deepEqual(chips.map(c => [c.textContent, c.className, c.getAttribute("aria-pressed")]),
  [["SAY", "chip on", "true"], ["TELL", "chip", "false"]]);
assert.ok(chips[1].getAttribute("data-tip") && chatRow.children[2].getAttribute("data-tip"), "every chat key has a tip");
nameBox.value = "Roleplay";
nameBox.dispatch("change");
chips[1].click();
chatRow.children[2].click();
$("add").click();
assert.deepEqual(take(), [["chatRename", { id: "t1", name: "Roleplay" }], ["chatToggle", { id: "t1", channel: "tell" }],
  ["chatRemove", { id: "t1" }], ["chatAdd", {}]]);
env.receive(view({ tab: "chat", chatFull: true, chat: [] }));
assert.equal($("add").disabled, true, "eight tabs: no more");
console.log("PASS: CHAT rows rename, pick channels, remove, and ADD TAB adds");

env.LotjI18n.set("pt-BR");
assert.deepEqual(take(), [["ready", {}]], "a new language asks for the view again");
console.log("PASS: a language change redraws");
