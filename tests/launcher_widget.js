// Launcher page script: each key posts "open" with its id; kit messages pass through.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const env = sandbox('<div class="case launcher"><div class="head" data-grip></div><div class="keys">'
  + '<button class="key amber" data-open="nav"><span class="lbl"></span></button>'
  + '<button class="key white" data-open="guide"><span class="lbl"></span></button></div></div>');
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
widgetScript.run("src/adapters/ui/lotj-launcher.lua", env);
assert.deepEqual(env.posted.splice(0), [["ready", {}]]);
env.document.querySelectorAll("[data-open]").forEach(key => key.click());
assert.deepEqual(env.posted.splice(0), [["open", { id: "nav" }], ["open", { id: "guide" }]]);
env.receive({ event: "script", on: false });
assert.ok(!env.document.body.classList.contains("script"));
env.receive(null);
console.log("PASS: launcher keys post open with their id");
