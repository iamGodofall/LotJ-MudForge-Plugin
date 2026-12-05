// LotjFull (UI kit, UI-07): text a rule cuts with an ellipsis (text-overflow
// or line-clamp) shows its full text (as its tip) on hover and keyboard focus.
const assert = require("node:assert/strict");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const KIT = "src/adapters/ui/lotj-ui-kit.lua";

const env = sandbox('<div id="row"><span id="cut">Lorem   ipsum\n dolor</span></div>'
  + '<p id="clamp">One two three four</p><button id="own" title="Mine"><span id="in">Go</span></button>'
  + '<div id="d1"><div id="d2"><div id="d3"><div id="d4"><b id="deep">x</b></div></div></div></div>');
const styles = new Map();
env.setTimeout = () => 1;
env.innerWidth = 400;
env.innerHeight = 300;
env.clearTimeout = () => {};
env.getComputedStyle = el => styles.get(el) || { textOverflow: "clip", webkitLineClamp: "none" };
widgetScript.run(KIT, env);
const { document } = env;
const $ = id => document.getElementById(id);
const size = (el, sw, cw, sh, ch) => Object.assign(el, { scrollWidth: sw, clientWidth: cw, scrollHeight: sh, clientHeight: ch });
const over = el => document.dispatch("mouseover", { target: el });

assert.ok(document.listeners.mouseover.length >= 1 && document.listeners.focusin.length >= 1);

// An ellipsis that really cuts: the title is the full text, spaces collapsed.
const cut = $("cut");
cut.textContent = "Lorem   ipsum\n dolor";
$("clamp").textContent = "One two three four";
styles.set(cut, { textOverflow: "ellipsis", webkitLineClamp: "none" });
size(cut, 200, 80, 12, 12);
over(cut);
assert.equal(cut.getAttribute("data-tip"), "Lorem ipsum dolor");
assert.equal(cut.getAttribute("data-full-title"), "");
// Once it fits again, the title we set goes away.
size(cut, 80, 80, 12, 12);
over(cut);
assert.equal(cut.getAttribute("data-tip"), null);
assert.equal(cut.getAttribute("data-full-title"), null);
console.log("PASS: an ellipsis that cuts shows the full text; one that fits shows none");

// A line clamp that cuts, reached from keyboard focus.
const clamp = $("clamp");
styles.set(clamp, { textOverflow: "clip", webkitLineClamp: "3" });
size(clamp, 100, 100, 60, 36);
document.dispatch("focusin", { target: clamp });
assert.equal(clamp.getAttribute("data-tip"), "One two three four");
console.log("PASS: a line clamp that cuts shows the full text on focus");

// A control's own tip wins; a cut child of nothing cut walks up and stops.
over($("in"));
assert.equal($("own").getAttribute("data-tip"), "Mine", "an own title is kept (as the tip)");
assert.equal($("in").getAttribute("data-tip"), null);
styles.set($("d4"), { textOverflow: "ellipsis" });
size($("d4"), 9, 1, 1, 1);
styles.set($("d1"), { textOverflow: "ellipsis" });
size($("d1"), 9, 1, 1, 1);
over($("deep"));
assert.equal($("d4").getAttribute("data-tip"), "", "the nearest cut box takes the title (empty text: empty title)");
$("d4").removeAttribute("data-tip");
$("d4").removeAttribute("data-full-title");
styles.delete($("d4"));
over($("deep"));
assert.equal($("d1").getAttribute("data-tip"), null, "the walk stops four boxes up");
console.log("PASS: own titles win and the walk stays near the pointer");

// UI-17: a touch screen has no hover: a press marks the cut box, so LotjTip's tap shows the full text.
{
  styles.set(cut, { textOverflow: "ellipsis", webkitLineClamp: "none" });
  size(cut, 200, 80, 12, 12);
  document.listeners.pointerdown.forEach(fn => fn({ target: cut, pointerType: "touch", clientX: 1, clientY: 1 }));
  assert.equal(cut.getAttribute("data-tip"), "Lorem ipsum dolor", "a finger on cut text gets its full text");
  document.listeners.pointerup.forEach(fn => fn({ target: cut, pointerType: "touch" }));
  assert.equal(document.body.children.find(el => el.id === "lotj-tip").textContent, "Lorem ipsum dolor", "and the tap shows it");
  size(cut, 80, 80, 12, 12);
  document.listeners.pointerdown.forEach(fn => fn({ target: cut, pointerType: "mouse", clientX: 1, clientY: 1 }));
  assert.equal(cut.getAttribute("data-tip"), "Lorem ipsum dolor", "a mouse press leaves it to hover");
  console.log("PASS: a tap on cut text shows its full text (UI-17)");
}
