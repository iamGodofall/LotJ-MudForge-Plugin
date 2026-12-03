// LotjLook (UI kit, UI-14 clean mode): a "look" message sets the page's look
// on <html> (data-clean), and listeners hear it; the kit handles it like theme.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const env = sandbox("<div></div>");
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
const html = env.document.documentElement;
const heard = [];
env.LotjLook.onChange(look => heard.push(look));
assert.equal(env.LotjUi.handle({ event: "look", clean: true }), true, "the kit owns the look message");
assert.equal(html.getAttribute("data-clean"), "");
assert.equal(JSON.stringify(heard), JSON.stringify([{ clean: true }]));
env.LotjUi.handle({ event: "look", clean: false });
assert.equal(html.getAttribute("data-clean"), null);
assert.equal(env.LotjLook.get().clean, false);
console.log("PASS: a look message turns clean mode on and off and tells listeners");
