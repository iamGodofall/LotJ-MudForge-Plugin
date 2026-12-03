// SHIP-02 cockpit component (src/adapters/ui/lotj-cockpit.lua): one canopy
// frame per console hardware, contacts placed through the canopy or as edge
// marks, the heading and its source, docked state, clicks and the right-click menu.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");
const locale = require("./support/locale.js");

const FILE = "src/adapters/ui/lotj-cockpit.lua";
const markup = /local MARKUP = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(FILE, "utf8"))[1];
const themes = fs.readFileSync("src/domain/deck-themes.lua", "utf8");
const HW = [...themes.matchAll(/hw = "([a-z]+)"/g)].map(m => m[1]);
assert.equal(HW.length, 18, "every deck theme has a hardware");

function page(hw, size) {
  const env = locale.install(sandbox(markup));
  env.document.documentElement.setAttribute("data-hw", hw);
  widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
  if (size) Object.assign(env.document.getElementById("cp-canopy"), size);
  env.menus = [];
  env.mudforge.showMenu = (items, event) => { env.menus.push({ items: JSON.parse(JSON.stringify(items)), event }); return true; };
  widgetScript.run(FILE, env);
  return env;
}

// Every console has its own canopy, and the page draws it at load.
let env = page("bridge");
const C = env.LotjCockpit;
assert.deepEqual(Object.keys(C.FRAMES).sort(), [...HW].sort(), "one frame per hardware, no more");
const $ = id => env.document.getElementById(id);
const frame = () => $("cp-frame").children.map(n => n.tagName + ":" + n.getAttribute("class"));
assert.ok(frame().length >= 3 && frame()[0] === "PATH:p", "the plate (windows cut out) first");
for (const hw of HW) {
  const shapes = C.FRAMES[hw];
  assert.equal(shapes[0][1].class, "p", hw + ": plate first, decoration over it");
  assert.match(shapes[0][1].d, /^M0 0H400V200H0Z /, hw + ": the plate covers the whole box");
  for (const [tag, attrs] of shapes) {
    assert.ok(["path", "circle"].includes(tag), hw);
    assert.ok(["p", "e", "s", "sh", "a", "al", "r", "d", "k", "tp"].includes(attrs.class), hw + " " + attrs.class);
  }
  C.theme(hw);
  assert.equal($("cp-frame").children.length, shapes.length, hw + " drawn");
}
const shapes = $("cp-frame").children.length;
C.theme("salvage"); // already drawn: left alone
assert.equal($("cp-frame").children.length, shapes);
C.theme("nonsense");
assert.equal($("cp-frame").children.length, C.FRAMES.freighter.length, "unknown hardware: the freighter");

// Off the seat the cockpit is hidden; the menu does nothing.
const blips = [
  { name: "Junker 24", category: "ship", dist: 345, target: true, ahead: true, inView: true, u: 0.5, v: 0.1 },
  { name: "Kuat Station", category: "station", dist: 584, target: false, ahead: true, inView: true, u: -0.2, v: 0.9 },
  { name: "Junker 32", category: "ship", dist: 908, target: false, ahead: false, inView: false, angle: 180 },
  { name: "Up there", ahead: false, inView: false, angle: 90 },
];
const view = extra => Object.assign({ space: true, hdg: { yaw: 45, pitch: -5 }, source: "move", blips, streak: 0.5,
  menu: [{ id: "autotrack", label: "AUTOTRACK" }, { id: "eject", label: "EJECT ▸" }],
  contactMenu: [{ id: "matchvector", label: "MATCHVECTOR" }] }, extra);
C.render(false);
assert.equal($("cockpit").hidden, true);
assert.equal(C.items(null).length, 0, "no cockpit, no menu");
assert.equal($("cp-canopy").getAttribute("tabindex"), "0", "the canopy takes focus for the ContextMenu key");

// In space with a heading: contacts through the canopy (u right, v up on one
// angular scale: the default 0.45 height/width ratio without a layout).
C.render(view());
assert.equal($("cockpit").hidden, false);
assert.equal($("cockpit").getAttribute("data-space"), "true");
assert.equal($("cp-canopy").style.props["--streak"], "0.5");
assert.equal($("cp-hdg").textContent, "HDG 045° −05°");
assert.match($("cp-hdg").getAttribute("data-tip"), /two ship positions/);
assert.equal($("cp-count").textContent, "2/4 IN VIEW · RADAR");
const kids = $("cp-blips").children;
assert.equal(kids.length, 4);
assert.equal(kids[0].className, "cp-blip ship target flip", "right half: the name runs left of the mark");
assert.equal(kids[0].style.left, "75.0%");
assert.equal(kids[0].style.top, (50 - 0.1 / 0.45 * 50).toFixed(1) + "%");
assert.equal(kids[0].children[1].textContent, "Junker 24 345");
assert.match(kids[0].getAttribute("data-tip"), /click to target/);
assert.equal(kids[1].className, "cp-blip station edge", "in the field but above the canopy: an edge mark");
assert.equal(kids[2].className, "cp-blip ship edge");
assert.equal(kids[2].style.left, "6.0%", "behind on the left: the left edge");
assert.equal(kids[2].children[0].style.props["--a"], "-180deg");
assert.equal(kids[3].className, "cp-blip ship edge", "no category: a ship");
assert.equal(kids[3].style.top, "20.0%", "straight up: the top edge, under the HUD line");
assert.equal(kids[3].children[1].textContent, "Up there ");
assert.match(kids[3].getAttribute("data-tip"), /off the canopy/);

// A click targets; the right-click menu names the contact or the canopy.
kids[0].click();
assert.deepEqual(env.posted.pop(), ["lock", { name: "Junker 24" }]);
// The deck opens items(at) with UI-09 menuOn; at.target picks the contact.
assert.deepEqual(JSON.parse(JSON.stringify(C.items({ target: kids[0].children[1], clientX: 5 }))), [{ type: "label", text: "Junker 24" },
  { type: "separator" }, { type: "item", id: "cockpit:matchvector:1", text: "MATCHVECTOR" }]);
assert.equal(C.items({ target: $("cp-sky") }).map(i => i.id || i.text || "-").join(), "COCKPIT,-,cockpit:autotrack,cockpit:eject");
assert.equal(C.items(null)[0].text, "COCKPIT", "the keyboard opens the canopy's own menu");
assert.equal(C.items({ target: { } })[0].text, "COCKPIT", "a target without closest(): the canopy");
C.render(view({ menu: [], contactMenu: [] }));
assert.equal(C.items({ target: $("cp-blips").children[0] }).length, 0, "nothing to offer: no empty menu");
assert.equal(env.menus.length, 0, "the component never opens a menu itself");

// No heading yet: nothing projected, the heading says how to get one.
C.render(view({ hdg: false, source: false, blips: [] }));
assert.equal($("cp-hdg").textContent, "HDG ? · move or FACE a contact");
assert.match($("cp-hdg").getAttribute("data-tip"), /game sends none/);
assert.equal($("cp-count").textContent, "");
assert.equal($("cp-blips").children.length, 0);
C.render(view({ source: "face", blips: [{ name: "Far", inView: true, u: 0, v: 0, dist: 0 }] }));
assert.match($("cp-hdg").getAttribute("data-tip"), /FACE/);
assert.equal($("cp-blips").children[0].children[1].textContent, "Far 0");

// Docked: the hangar.
C.render(view({ space: false, hdg: false, source: false, blips: [], streak: 0 }));
assert.equal($("cockpit").getAttribute("data-space"), "false");
assert.equal($("cp-hdg").textContent, "HANGAR");
assert.equal($("cp-canopy").style.props["--streak"], "0");
C.render(view({ space: false, streak: undefined }));
assert.equal($("cp-canopy").style.props["--streak"], "0");

// A laid-out canopy uses its own height/width.
env = page("rebel", { clientWidth: 400, clientHeight: 100 });
env.LotjCockpit.render(view({ blips: [{ name: "A", category: "planet", inView: true, u: 0, v: 0.2, dist: 9 }] }));
assert.equal(env.document.getElementById("cp-blips").children[0].style.top, "10.0%");
assert.equal(env.document.getElementById("cp-frame").children.length, env.LotjCockpit.FRAMES.rebel.length);

// A page without the canopy (another part) loads quietly.
const bare = locale.install(sandbox("<div></div>"));
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", bare);
widgetScript.run(FILE, bare);
bare.LotjCockpit.theme("bridge");

console.log("PASS: cockpit canopy per console, contacts, heading, docked, clicks and menu");
