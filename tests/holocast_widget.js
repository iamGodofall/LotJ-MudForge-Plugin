// COMMS-04 holo projection (src/adapters/ui/lotj-holocast.lua): a broadcast
// projects from the top, shrinks into a projector chip after SHOW_MS, chips
// stack newest first, a click projects again, ✕ dismisses (posts uncast).
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");
const locale = require("./support/locale.js");

const LUA = "src/adapters/ui/lotj-holocast.lua";
const markup = /local MARKUP = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];

function make(withTimers) {
  const env = locale.install(sandbox(markup));
  const timers = [];
  if (withTimers) env.setTimeout = (fn, ms) => timers.push({ fn, ms });
  widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
  widgetScript.run(LUA, env);
  const fire = ms => { const due = timers.filter(t => t.ms === ms); due.forEach(t => timers.splice(timers.indexOf(t), 1)); due.forEach(t => t.fn()); };
  return { env, h: env.LotjHolocast, root: env.document.getElementById("holocast"), tray: env.document.getElementById("hc-tray"), fire, timers };
}
const text = node => node.children.length ? node.children.map(text).join("") : node.textContent;
const casts = root => root.children.filter(c => c.classList.contains("hc-cast"));

{
  const { env, h, root, tray, fire } = make(true);
  env.posted.splice(0);
  assert.equal(h.receive({ event: "holocast", cast: { id: 1, from: "Nar Shaddaa", text: "Cheap spice!", private: true } }), true);
  const shown = casts(root);
  assert.equal(shown.length, 1);
  assert.equal(shown[0].getAttribute("role"), "status");
  assert.match(text(shown[0]), /HOLONET BROADCAST · Nar Shaddaa/);
  assert.match(text(shown[0]), /PRIVATE SIGNAL/);
  assert.match(text(shown[0]), /Cheap spice!/);
  assert.equal(tray.children.length, 0, "no chip while it projects");
  assert.ok(root.classList.contains("casting"), "the chips hide while a projection is on screen (live 2026-12-07)");
  fire(h.SHOW_MS);
  assert.ok(shown[0].classList.contains("out"), "it shrinks away");
  assert.equal(tray.children.length, 1);
  const chip = tray.children[0];
  assert.ok(chip.classList.contains("private"));
  assert.equal(chip.children[0].getAttribute("title"), "Nar Shaddaa: Cheap spice!", "hover shows the message");
  assert.ok(!root.classList.contains("casting"), "and come back when it shrinks");
  assert.equal(tray.getAttribute("data-more"), "0", "one chip: nothing more behind it");
  fire(400);
  assert.equal(casts(root).length, 0, "gone after the shrink");
  console.log("PASS: a broadcast projects, then waits as a projector chip");

  h.receive({ event: "holocast", cast: { id: 2, from: "", text: "first" } });
  h.receive({ event: "holocast", cast: { id: 3, from: "Coruscant", text: "second" } });
  assert.equal(casts(root).filter(c => !c.classList.contains("out")).length, 1, "a newer one sends the old to the tray");
  assert.deepEqual(tray.children.map(c => c.getAttribute("data-cast")), ["2", "1"], "newest first");
  assert.match(text(tray.children[0]), /unknown source/);
  casts(root).filter(c => !c.classList.contains("out"))[0].click();
  assert.deepEqual(tray.children.map(c => c.getAttribute("data-cast")), ["3", "2", "1"], "a click minimises it");
  fire(h.SHOW_MS);
  assert.equal(tray.children.length, 3, "a late timer adds nothing twice");
  assert.equal(tray.getAttribute("data-more"), "2", "a phone shows the newest chip and +2");
  assert.equal(env.document.documentElement.getAttribute("data-hc"), "3", "the page knows how many wait");
  console.log("PASS: projections stack as chips, newest first");

  tray.children[1].children[0].click();
  assert.match(text(casts(root).filter(c => !c.classList.contains("out"))[0]), /first/, "a chip click projects again");
  assert.equal(tray.children.length, 3, "the chip stays while it projects");
  tray.children[1].children[1].click();
  assert.deepEqual(env.posted.splice(0), [["uncast", { id: 2 }]]);
  assert.deepEqual(tray.children.map(c => c.getAttribute("data-cast")), ["3", "1"]);
  assert.equal(tray.getAttribute("data-more"), "1");
  assert.ok(!root.classList.contains("casting"), "dismissing the projected chip ends the projection");
  assert.equal(casts(root).filter(c => !c.classList.contains("out") && c.parent).length, 0, "its projection goes too");
  tray.children[0].children[1].click();
  assert.deepEqual(plain(h.chips()), [1]);
  console.log("PASS: ✕ dismisses a chip and tells Lua");

  // The projection's own ✕ (a phone's chip is only the icon): it dismisses, and the click
  // that bubbles up to the projection does not dock it again.
  h.receive({ event: "holocast", cast: { id: 7, from: "GNI Report", text: "crime" } });
  const live = casts(root).filter(c => !c.classList.contains("out") && c.parent)[0];
  const x = live.children[1].children[0].children.find(c => c.classList.contains("hc-x"));
  assert.equal(x.getAttribute("aria-label"), "Dismiss this broadcast");
  env.posted.splice(0);
  x.click();
  live.click();
  assert.deepEqual(env.posted.splice(0), [["uncast", { id: 7 }]]);
  assert.deepEqual(plain(h.chips()), [1], "not docked again");
  assert.ok(!root.classList.contains("casting"));
  console.log("PASS: the projection's ✕ dismisses it");

  h.receive({ event: "holocasts", casts: { "1": { id: 9, from: "A", text: "a" }, "2": { id: 8, from: "B", text: "b" }, "3": null } });
  assert.deepEqual(tray.children.map(c => c.getAttribute("data-cast")), ["9", "8"], "a reload brings the chips back, newest first");
  assert.equal(tray.getAttribute("data-more"), "1");
  assert.equal(casts(root).filter(c => !c.classList.contains("out")).length, 0, "without projecting");
  h.receive({ event: "holocasts", casts: [] });
  h.receive({ event: "holocasts" });
  assert.equal(tray.children.length, 0);
  assert.equal(tray.getAttribute("data-more"), "0");
  assert.equal(env.document.documentElement.getAttribute("data-hc"), "0");
  assert.equal(h.receive({ event: "holocast" }), true, "a message without a cast is ignored");
  assert.equal(h.receive({ event: "view" }), false);
  assert.equal(h.receive(null), false);
  console.log("PASS: a reloaded page gets every kept chip");
}

{ // the projection is drawn over the chip tray, not under it (live 2026-12-07)
  const css = /local CSS = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
  assert.match(css, /\.hc-cast\{[^}]*z-index:20/, "the projection is above the tray (z 15)");
  assert.ok(css.includes(".casting .hc-tray{visibility:hidden}"), "the chips hide while it projects");
  console.log("PASS: a projection is never under its chips");
}

function plain(v) { return JSON.parse(JSON.stringify(v)); }

{ // without timers (a host with no setTimeout) the projection stays until clicked
  const { h, root, tray } = make(false);
  h.receive({ event: "holocast", cast: { id: 1, from: "X", text: "y" } });
  casts(root)[0].click();
  assert.equal(casts(root).length, 0, "removed at once");
  assert.equal(tray.children.length, 1);
  console.log("PASS: no timers: a click minimises at once");
}
