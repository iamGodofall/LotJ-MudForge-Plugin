// LotjIcon (UI kit, UI-10): a list row's icon, from the page's LotjIconSet,
// in its group's colour, hidden from screen readers.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const KIT = "src/adapters/ui/lotj-ui-kit.lua";

const env = sandbox("<div></div>");
env.LotjIconSet = { blaster: '<path d="M1 1"/>', item: '<path d="M2 2"/>' };
widgetScript.run(KIT, env);
const blaster = env.LotjIcon("blaster", "arms");
assert.equal(blaster.className, "ico kind-arms");
assert.equal(blaster.getAttribute("aria-hidden"), "true");
assert.equal(blaster.innerHTML, '<svg viewBox="0 0 512 512" focusable="false"><path d="M1 1"/></svg>');
assert.equal(env.LotjIcon("unknown").innerHTML, '<svg viewBox="0 0 512 512" focusable="false"><path d="M2 2"/></svg>',
  "an unknown icon falls back to the box");
assert.equal(env.LotjIcon("unknown").className, "ico kind-misc");
console.log("PASS: LotjIcon draws the named icon in its group's colour");

const bare = sandbox("<div></div>");
widgetScript.run(KIT, bare);
assert.equal(bare.LotjIcon("blaster").innerHTML, undefined, "a page without icons draws an empty span");
console.log("PASS: a page without LotjIconSet gets an empty icon");
