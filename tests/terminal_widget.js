// Own terminal page script: ANSI SGR colours (16, 256, truecolour), batched
// lines, retraction by id, the scrollback cap, command history on up/down,
// the secret (password) input and focus requests.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const LUA = "src/adapters/ui/lotj-terminal.lua";
const body = /local BODY = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
const env = sandbox(body);
let selection = "";
env.getSelection = () => selection;
widgetScript.run("src/adapters/ui/lotj-ui-kit.lua", env);
widgetScript.run(LUA, env);
const { document, posted } = env;
const $ = id => document.getElementById(id);
const take = () => posted.splice(0);
const out = $("term-out");
const input = $("term-input");
const ESC = "\x1b";

assert.deepEqual(take(), [["ready", {}]]);

// ANSI parsing
// The page runs in its own realm: compare plain copies.
const parse = (text, from) => JSON.parse(JSON.stringify(env.LotjTerm.parse(text, from)));
let state = env.LotjTerm.initial();
let parsed = parse(`${ESC}[1;31mRed ${ESC}[0mplain`, state);
assert.equal(parsed.segments[0].text, "Red ");
assert.equal(parsed.segments[0].style.color, "#ff8a78", "bold red is the bright red");
assert.equal(parsed.segments[0].style.fontWeight, "bold");
assert.deepEqual(parsed.segments[1], { text: "plain", style: {} });
parsed = parse(`${ESC}[38;5;196mA${ESC}[38;5;9mB${ESC}[38;5;244mC${ESC}[48;5;21mD`, state);
assert.deepEqual(parsed.segments.map(s => s.style.color), ["rgb(255,0,0)", "#ff8a78", "rgb(128,128,128)", "rgb(128,128,128)"]);
assert.equal(parsed.segments[3].style.backgroundColor, "rgb(0,0,255)");
parsed = parse(`${ESC}[38;2;10;20;30;48;2;1;2;3mT${ESC}[39;49mU`, state);
assert.equal(parsed.segments[0].style.color, "rgb(10,20,30)");
assert.equal(parsed.segments[0].style.backgroundColor, "rgb(1,2,3)");
assert.deepEqual(parsed.segments[1].style, {});
parsed = parse(`${ESC}[94;101;2;3;4mX${ESC}[22;23;24mY${ESC}[7mZ${ESC}[27;44;33m!`, state);
assert.deepEqual(parsed.segments[0].style, { color: "#8cc4ff", backgroundColor: "#ff8a78", opacity: "0.7",
  fontStyle: "italic", textDecoration: "underline" });
assert.deepEqual(parsed.segments[1].style, { color: "#8cc4ff", backgroundColor: "#ff8a78" });
assert.deepEqual(parsed.segments[2].style, { color: "#ff8a78", backgroundColor: "#8cc4ff" }, "inverse swaps");
assert.deepEqual(parsed.segments[3].style, { color: "#ffb13b", backgroundColor: "#5aa8ff" });
parsed = parse(`${ESC}[7mI`, env.LotjTerm.initial());
assert.deepEqual(parsed.segments[0].style, { color: "#070a05", backgroundColor: "#a8e86a" }, "inverse of defaults");
parsed = parse(`${ESC}[38;9mx${ESC}[38;5mY${ESC}[2Ka${ESC}]0;title${String.fromCharCode(7)}b${ESC}=c${ESC}[mD`, env.LotjTerm.initial());
assert.equal(parsed.segments.map(s => s.text).join(""), "xYabcD", "other escapes are dropped");
state = parse(`${ESC}[32mcarried`, env.LotjTerm.initial()).state;
assert.equal(parse("next line", state).segments[0].style.color, "#8ff06a", "colour carries to the next line");
assert.equal(parse("", state).segments.length, 0);
console.log("PASS: ANSI SGR 16, 256 and truecolour colours");

// lines render as spans; batches append
out.scrollTop = 0; out.clientHeight = 100; out.scrollHeight = 100;
env.receive({ event: "reset", lines: { "1": { id: 1, text: `${ESC}[31mone${ESC}[0m` }, "2": { id: 2, text: "two" } }, secret: false });
assert.equal(out.children.length, 2);
assert.equal(out.children[0].children[0].style.color, "#ff5a45");
assert.equal(out.children[0].getAttribute("data-id"), "1");
assert.equal(out.scrollTop, 100, "pinned to the bottom");
out.scrollTop = 0; out.scrollHeight = 500;
env.receive({ event: "lines", lines: { "1": { id: 3, text: "you> look", kind: "echo" } } });
assert.ok(out.children[2].classList.contains("echo"));
assert.equal(out.scrollTop, 0, "scrolled up: stays put");
console.log("PASS: lines render with their colours and batches append");

// retract removes lines by id
env.receive({ event: "retract", ids: { "1": 2, "2": 99 } });
assert.deepEqual(out.children.map(l => l.getAttribute("data-id")), ["1", "3"]);
console.log("PASS: retracted lines leave the page");

// the cap drops the oldest line
for (let id = 10; id < 10 + env.LotjTerm.LIMIT; id++) env.receive({ event: "lines", lines: [{ id, text: "x" }] });
assert.equal(out.children.length, env.LotjTerm.LIMIT);
assert.equal(out.children[0].getAttribute("data-id"), "10");
env.receive({ event: "reset", lines: {} });
assert.equal(out.children.length, 0);
console.log("PASS: the page keeps at most LIMIT lines");

// commands and history
const key = (k) => input.dispatch("keydown", { key: k });
input.value = "look"; key("Enter");
input.value = "look"; key("Enter");
input.value = "score"; key("Enter");
input.value = ""; key("Enter");
assert.deepEqual(take(), [["command", { text: "look" }], ["command", { text: "look" }], ["command", { text: "score" }],
  ["command", { text: "" }]]);
input.value = "draft";
key("ArrowUp"); assert.equal(input.value, "score");
key("ArrowUp"); assert.equal(input.value, "look", "repeats are stored once");
key("ArrowUp"); assert.equal(input.value, "look", "stops at the oldest");
key("ArrowDown"); assert.equal(input.value, "score");
key("ArrowDown"); assert.equal(input.value, "draft", "back to the draft");
key("ArrowDown"); assert.equal(input.value, "draft");
key("Escape"); assert.equal(input.value, "");
key("a");
for (let i = 0; i < 120; i++) { input.value = "cmd" + i; key("Enter"); }
take();
for (let i = 0; i < 200; i++) key("ArrowUp");
assert.equal(input.value, "cmd20", "history keeps 100 commands");
console.log("PASS: Enter sends; up/down walk the history");

// secret input after a password prompt: not kept in history
env.receive({ event: "secret", on: true });
assert.equal(input.getAttribute("type"), "password");
input.value = "hunter2"; key("Enter");
assert.deepEqual(take(), [["command", { text: "hunter2" }]]);
env.receive({ event: "secret", on: false });
assert.equal(input.getAttribute("type"), "text");
key("ArrowUp");
assert.notEqual(input.value, "hunter2", "a password never enters the history");
env.receive({ event: "reset", lines: [], secret: true });
assert.equal(input.getAttribute("type"), "password");
console.log("PASS: a password is typed hidden and never kept");

// focus requests and clicks on the scrollback
document.activeElement = null;
env.receive({ event: "focus", text: "say " });
assert.equal(document.activeElement, input);
assert.equal(input.value, "say ");
env.receive({ event: "focus" });
assert.equal(input.value, "say ", "no text keeps what is typed");
document.activeElement = null;
out.click();
assert.equal(document.activeElement, input, "a click on the scrollback focuses the input");
document.activeElement = null;
selection = "copy me";
out.click();
assert.equal(document.activeElement, null, "selecting text to copy keeps the selection");
env.receive({ event: "script", on: false });
env.receive(null);
env.receive({ event: "unknown" });
console.log("PASS: focus requests and scrollback clicks");
