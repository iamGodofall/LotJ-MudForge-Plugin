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
assert.equal(JSON.stringify(heard), JSON.stringify([{ clean: true, read: false }]));
env.LotjUi.handle({ event: "look", clean: false });
assert.equal(html.getAttribute("data-clean"), null);
assert.equal(env.LotjLook.get().clean, false);
console.log("PASS: a look message turns clean mode on and off and tells listeners");

// UI-13 reading aid: data-read on <html>, and the reading font's stylesheet,
// loaded once, only when the aid is first turned on.
const links = () => env.document.head.children.filter(el => el.tagName === "LINK");
assert.equal(links().length, 0, "no font download until the aid is on");
env.LotjUi.handle({ event: "look", clean: false, read: true });
assert.equal(html.getAttribute("data-read"), "");
assert.equal(html.getAttribute("data-clean"), null, "the two switches are independent");
assert.equal(links().length, 1);
assert.match(links()[0].getAttribute("href"), /fonts\.googleapis\.com\/css2\?family=Atkinson\+Hyperlegible/);
assert.equal(links()[0].getAttribute("rel"), "stylesheet");
env.LotjUi.handle({ event: "look", clean: true, read: true });
assert.equal(links().length, 1, "loaded once");
assert.equal(html.getAttribute("data-clean"), "", "both together");
env.LotjUi.handle({ event: "look", read: false });
assert.equal(html.getAttribute("data-read"), null);
console.log("PASS: the reading aid marks the page and loads its font once");
