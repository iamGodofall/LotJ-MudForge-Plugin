// Fixed deck page: renders the view, the terminal lines and their retraction,
// and posts the command slot, history, quick keys, channels and FULL buttons.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync("src/adapters/ui/lotj-deck.lua", "utf8"))[1];
const env = sandbox(body);
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
widgetScript.run("src/adapters/ui/lotj-deck.lua", env);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);
assert.deepEqual(take(), [["ready", {}]]);

const keys = [{ id: "radar", label: "RADAR", command: "radar", color: "amber" },
  { id: "land", label: "LAND", command: "land", color: "green", dark: true }, { id: "x", label: "X" }];
const lights = [{ id: "shields", label: "SHIELDS UP", color: "green", on: true }, { id: "hull", label: "HULL", color: "amber", on: false }];
function view(extra) {
  return Object.assign({ place: "ground", combat: false, keys, lights, vitals: ["HP 1/2"], room: false, ship: false,
    enemy: false, target: false, radar: false, channel: "all", unread: {}, log: [] }, extra);
}

// Ground: no room yet, empty right column.
env.receive({ event: "view", view: view() });
assert.equal($("deck").className, "deck ground");
assert.equal($("room-name").textContent, "NO ROOM DATA");
assert.equal($("st-nav").textContent, "—");
assert.equal($("st-comms").textContent, "quiet");
assert.equal($("target-name").textContent, "NO TARGET");
assert.equal($("quick").children.length, 3);
assert.equal($("lights").children[0].className, "light green on");
assert.equal($("vitals").children[0].textContent, "HP 1/2");

// Ship, combat, room, radar, target, chat with a filter and unread.
env.receive({ event: "view", view: view({
  place: "ship", combat: true,
  room: { name: "Cockpit", description: ["Stars."], exits: [{ short: "s" }], entities: ["a pilot"] },
  ship: { speed: "Sp: 1/2", gauges: [{ id: "shield", label: "SH", text: "1/2", pct: 50 },
    { id: "hull", label: "HL", text: "N/A" }, { id: "energy", label: "EN", text: "3/4", pct: 75 }, { id: "x", label: "X", text: "0" }] },
  radar: { contacts: 2 }, target: { name: "Junker 24", status: "sent" },
  channel: "ooc", unread: { local: 2 },
  log: [{ channel: "ooc", sender: "Kyle", text: "hi" }, { channel: "local", text: "hey" }],
}) });
assert.equal($("deck").className, "deck ship combat");
assert.equal($("room-name").textContent, "Cockpit");
assert.equal($("room-exits").textContent, "(S)");
assert.equal($("room-here").children[0].textContent, "· a pilot");
assert.equal($("st-nav").textContent, "CONTACTS 2");
assert.equal($("st-comms").textContent, "2 NEW");
assert.equal($("st-systems").textContent, "SH 1/2 · HL N/A · EN 3/4 · X 0");
assert.equal($("dial-speed-text").textContent, "Sp: 1/2");
assert.equal($("dial-energy-text").textContent, "ENERGY 3/4");
assert.equal($("arc-shield").style.width, "50%");
assert.equal($("arc-hull").style.width, "0%");
assert.equal($("target-name").textContent, "TARGET LOCK Junker 24");
assert.equal($("target-info").textContent, "STATUS SENT");
assert.equal($("log").children.length, 1, "only the selected channel");
assert.ok($("channels").children[1].classList.contains("unread"));
assert.ok($("channels").children[4].classList.contains("active"));
env.receive({ event: "view", view: view({ place: "ship", ship: { speed: "Sp: N/A", gauges: [{ id: "hull", label: "HL", text: "1/1" }] },
  room: { name: "" }, target: { status: "none" } }) });
assert.equal($("room-name").textContent, "NO ROOM DATA");
assert.equal($("st-nav").textContent, "radar idle");
assert.equal($("target-name").textContent, "NO TARGET");
env.receive({ event: "view", view: view({ log: [{ channel: "all", text: "news" }] }) });
assert.equal($("log").children.length, 1);
console.log("PASS: the deck draws ground, ship, room, stations, target, chat and lights");

// Quick keys, channels and FULL post; dark keys do nothing.
$("quick").children[0].click();
$("quick").children[1].click();
$("channels").children[2].click();
document.querySelectorAll("[data-full]")[0].click();
assert.deepEqual(take(), [["key", { id: "radar" }], ["channel", { name: "commnet" }], ["open", { station: "nav" }]]);

// Terminal: lines, scroll stick, cap, retraction of room text.
const term = $("term");
term.scrollTop = 0; term.clientHeight = 100; term.scrollHeight = 100;
env.receive({ event: "line", id: 1, text: "Docking Bay 94" });
env.receive({ event: "line", id: 2, text: "A wide hangar." });
env.receive({ event: "line", id: 3, text: "Obvious exits:" });
assert.equal(term.children.length, 3);
assert.equal(term.children[0].getAttribute("data-id"), "1");
env.receive({ event: "retract", lines: ["A wide hangar.  "] });
assert.deepEqual(term.children.map(c => c.textContent), ["Docking Bay 94", "Obvious exits:"]);
term.scrollTop = 0; term.clientHeight = 10; term.scrollHeight = 500;
for (let i = 0; i < 2001; i++) env.receive({ event: "line", id: 10 + i, text: "l" + i });
assert.equal(term.children.length, 2000, "the terminal keeps 2000 lines");
assert.equal(term.scrollTop, 0, "scrolled up: new lines do not pull the view down");

// Command slot and history.
const input = $("cmd");
const press = key => $("cmd").dispatch("keydown", { key });
press("ArrowUp");
assert.equal(input.value, "", "no history yet");
input.value = "look";
$("slot").dispatch("submit");
input.value = "  ";
$("slot").dispatch("submit");
for (let i = 0; i < 101; i++) { input.value = "c" + i; $("slot").dispatch("submit"); }
assert.deepEqual(take().slice(0, 2), [["submit", { text: "look" }], ["submit", { text: "  " }]]);
press("ArrowUp");
assert.equal(input.value, "c100");
press("ArrowUp");
assert.equal(input.value, "c99");
press("ArrowDown");
press("ArrowDown");
assert.equal(input.value, "", "back past the newest clears the line");
press("Enter");

// Focus and other messages.
env.receive({ event: "focus" });
env.receive({ event: "theme", vars: {} });
env.receive({ event: "other" });
env.receive(null);
console.log("PASS: terminal lines, retraction, command slot and history");
