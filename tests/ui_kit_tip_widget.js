// LotjTip (UI kit, UI-11): one hover tip per page for every element with
// data-tip, data-t-tip or a title. It opens after a pause on hover, at once on
// focus, below the element (above it when there is no room), inside the
// window, and closes on Escape, a press, leaving or blurring.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const KIT = "src/adapters/ui/lotj-ui-kit.lua";

const env = sandbox('<button id="go" title="Travel to the next room"><span id="inner">GO</span></button>'
  + '<button id="hold" data-t-tip="tip.hold">H</button><input id="say" data-tip="Type what you say">'
  + '<p id="plain">plain</p><div id="log"><p id="line" title="Echo of your command">look</p></div>');
const timers = [];
env.setTimeout = (fn, ms) => { timers.push({ fn, ms }); return timers.length; };
env.clearTimeout = id => { if (timers[id - 1]) timers[id - 1].cleared = true; };
env.innerWidth = 400;
env.innerHeight = 300;
env.getComputedStyle = el => ({ textOverflow: "clip", webkitLineClamp: "none", overflowY: el.id === "log" ? "auto" : "visible" });
env.LotjStrings = { "tip.hold": "Hold position" };
widgetScript.run(KIT, env);
const { document } = env;
const $ = id => document.getElementById(id);
const fire = () => timers.filter(t => !t.cleared && !t.done).forEach(t => { t.done = true; t.fn(); });
const tip = () => $("lotj-tip") || document.body.children.find(el => el.id === "lotj-tip");

// data-t-tip is filled by LotjI18n.apply like the other data-t-* attributes.
env.LotjI18n.apply();
assert.equal($("hold").getAttribute("data-tip"), "Hold position");
console.log("PASS: data-t-tip fills data-tip from the strings");

// Hover: a title becomes the tip (no native grey tip), shown after a pause.
const go = $("go");
go.rect = { left: 100, top: 50, right: 140, bottom: 70, width: 40, height: 20 };
document.dispatch("mouseover", { target: $("inner") });
assert.equal(go.getAttribute("title"), null, "the title moves to data-tip");
assert.equal(go.getAttribute("data-tip"), "Travel to the next room");
assert.equal(timers[0].ms, 350);
assert.equal(tip(), undefined, "nothing until the pause ends");
fire();
const box = tip();
assert.equal(box.textContent, "Travel to the next room");
assert.equal(box.hidden, false);
assert.equal(box.getAttribute("role"), "tooltip");
assert.equal(go.getAttribute("aria-describedby"), "lotj-tip");
assert.equal(box.style.top, "76px", "below the element, never over it");
assert.equal(box.style.left, "120px");
assert.ok(document.head.children.some(el => el.tagName === "STYLE" && /white-space:pre-line/.test(el.textContent)),
  "a tip keeps its line breaks, like the native title");
assert.ok(document.head.children.some(el => el.tagName === "STYLE" && /#lotj-tip\{position:fixed;z-index:29/.test(el.textContent)
  && /pointer-events:none/.test(el.textContent)), "its CSS comes with it: fixed, popover level, no clicks");
// Moving inside the same element keeps it.
document.dispatch("mouseover", { target: go });
assert.equal(box.hidden, false);
console.log("PASS: hover shows a title as our tip below the element after a pause");

// Leaving to an element with no tip closes it; a pending tip is cancelled.
document.dispatch("mouseover", { target: $("plain") });
assert.equal(box.hidden, true);
assert.equal(go.getAttribute("aria-describedby"), null);
document.dispatch("mouseover", { target: go });
document.dispatch("mouseover", { target: $("plain") });
fire();
assert.equal(box.hidden, true, "a pending tip is cancelled when the pointer leaves");
console.log("PASS: leaving closes the tip and cancels a pending one");

// Focus shows it at once; no room below: above; clamped inside the window.
const say = $("say");
say.rect = { left: 380, top: 280, right: 400, bottom: 296, width: 20, height: 16 };
box.offsetWidth = 100;
box.offsetHeight = 20;
document.dispatch("focusin", { target: say });
assert.equal(box.textContent, "Type what you say");
assert.equal(box.style.top, "254px", "above when there is no room below");
assert.equal(box.style.left, "296px", "clamped inside the window");
document.dispatch("focusout", { target: say });
assert.equal(box.hidden, true);
// Not enough room above either: it stays below.
say.rect = { left: 0, top: 10, right: 20, bottom: 290, width: 20, height: 280 };
document.dispatch("focusin", { target: say });
assert.equal(box.style.top, "296px");
assert.equal(box.style.left, "4px");
document.dispatch("keydown", { key: "a" });
assert.equal(box.hidden, false, "other keys keep it");
document.dispatch("keydown", { key: "Escape" });
assert.equal(box.hidden, true, "Escape closes it");
document.dispatch("focusin", { target: say });
document.dispatch("pointerdown", { target: say });
assert.equal(box.hidden, true, "a press closes it");
document.dispatch("focusin", { target: $("plain") });
assert.equal(box.hidden, true, "focus on an element without a tip shows nothing");
console.log("PASS: focus shows it at once, flips above, clamps, and closes on blur, Escape and press");

// A line at the foot of a scrolling box (the RP LOG over the CMD bar): the
// box's bottom is the floor, so the tip flips above instead of being covered.
const log = $("log"), line = $("line");
log.rect = { left: 0, top: 100, right: 400, bottom: 200, width: 400, height: 100 };
line.rect = { left: 10, top: 180, right: 60, bottom: 196, width: 50, height: 16 };
document.dispatch("focusin", { target: line });
assert.equal(box.style.top, "154px", "above the line: no room before the log's bottom");
document.dispatch("focusout", { target: line });
line.rect = { left: 10, top: 110, right: 60, bottom: 126, width: 50, height: 16 };
document.dispatch("focusin", { target: line });
assert.equal(box.style.top, "132px", "room inside the log: below as usual");
console.log("PASS: a tip at the foot of a scrolling box flips above it");
