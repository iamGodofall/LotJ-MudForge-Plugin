// Own terminal component page script: ANSI SGR colours (16, 256, truecolour),
// batched lines, retraction by id, the scrollback cap, the command history
// the deck's command slot asks for, and the secret (password) state.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const LUA = "src/adapters/ui/lotj-terminal.lua";
const markup = /local MARKUP = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
const env = sandbox(markup);
widgetScript.run(LUA, env);
const { document, posted } = env;
const take = () => posted.splice(0);
const term = env.LotjTerminal;
const out = document.getElementById("lotj-term-out");
const ESC = "\x1b";

assert.deepEqual(take(), [["term.ready", {}]]);

// ANSI parsing. The page runs in its own realm: compare plain copies.
const parse = (text, from) => JSON.parse(JSON.stringify(term.parse(text, from)));
const fresh = () => term.initial();
let parsed = parse(`${ESC}[1;31mRed ${ESC}[0mplain`, fresh());
assert.equal(parsed.segments[0].text, "Red ");
assert.equal(parsed.segments[0].style.color, "#ff8a78", "bold red is the bright red");
assert.equal(parsed.segments[0].style.fontWeight, "bold");
assert.deepEqual(parsed.segments[1], { text: "plain", style: {} });
parsed = parse(`${ESC}[38;5;196mA${ESC}[38;5;9mB${ESC}[38;5;244mC${ESC}[48;5;21mD`, fresh());
assert.deepEqual(parsed.segments.map(s => s.style.color), ["rgb(255,0,0)", "#ff8a78", "rgb(128,128,128)", "rgb(128,128,128)"]);
assert.equal(parsed.segments[3].style.backgroundColor, "rgb(0,0,255)");
parsed = parse(`${ESC}[38;2;10;20;30;48;2;1;2;3mT${ESC}[39;49mU`, fresh());
assert.equal(parsed.segments[0].style.color, "rgb(10,20,30)");
assert.equal(parsed.segments[0].style.backgroundColor, "rgb(1,2,3)");
assert.deepEqual(parsed.segments[1].style, {});
parsed = parse(`${ESC}[94;101;2;3;4mX${ESC}[22;23;24mY${ESC}[7mZ${ESC}[27;44;33m!`, fresh());
assert.deepEqual(parsed.segments[0].style, { color: "#8cc4ff", backgroundColor: "#ff8a78", opacity: "0.7",
  fontStyle: "italic", textDecoration: "underline" });
assert.deepEqual(parsed.segments[1].style, { color: "#8cc4ff", backgroundColor: "#ff8a78" });
assert.deepEqual(parsed.segments[2].style, { color: "#ff8a78", backgroundColor: "#8cc4ff" }, "inverse swaps");
assert.deepEqual(parsed.segments[3].style, { color: "#ffb13b", backgroundColor: "#5aa8ff" });
parsed = parse(`${ESC}[7mI`, fresh());
assert.deepEqual(parsed.segments[0].style, { color: "#0a0804", backgroundColor: "#f0b13a" }, "inverse of the amber console");
parsed = parse(`${ESC}[38;9mx${ESC}[38;5mY${ESC}[2Ka${ESC}]0;title${String.fromCharCode(7)}b${ESC}=c${ESC}[mD`, fresh());
assert.equal(parsed.segments.map(s => s.text).join(""), "xYabcD", "other escapes are dropped");
const carried = parse(`${ESC}[32mcarried`, fresh()).state;
assert.equal(parse("next line", carried).segments[0].style.color, "#8ff06a", "colour carries to the next line");
assert.equal(parse("", carried).segments.length, 0);
console.log("PASS: ANSI SGR 16, 256 and truecolour colours");

// lines render as spans; batches append; echoes are marked and do not carry colour
let secrets = [];
term.onSecret = on => secrets.push(on);
out.scrollTop = 0; out.clientHeight = 100; out.scrollHeight = 100;
assert.equal(term.receive({ event: "term.reset", lines: { "1": { id: 1, text: `${ESC}[31mone` }, "2": { id: 2, text: "two" } }, secret: false }), true);
assert.equal(out.children.length, 2);
assert.equal(out.children[0].children[0].style.color, "#ff5a45");
assert.equal(out.children[1].children[0].style.color, "#ff5a45", "the colour carries into the next line");
assert.equal(out.children[0].getAttribute("data-id"), "1");
assert.equal(out.scrollTop, 100, "pinned to the bottom");
out.scrollTop = 0; out.scrollHeight = 500;
term.receive({ event: "term.lines", lines: { "1": { id: 3, text: "look", kind: "echo" } } });
assert.ok(out.children[2].classList.contains("echo"));
assert.equal(out.children[2].children[0].textContent, "> look");
assert.equal(out.scrollTop, 0, "scrolled up: stays put");
console.log("PASS: lines render with their colours and batches append");

// retract removes lines by id
term.receive({ event: "term.retract", ids: { "1": 2, "2": 99, "3": null } });
assert.deepEqual(out.children.map(l => l.getAttribute("data-id")), ["1", "3"]);
console.log("PASS: retracted lines leave the page");

// the cap drops the oldest line
for (let id = 10; id < 10 + term.LIMIT; id++) term.receive({ event: "term.lines", lines: [{ id, text: "x" }] });
assert.equal(out.children.length, term.LIMIT);
assert.equal(out.children[0].getAttribute("data-id"), "10");
term.receive({ event: "term.reset", lines: {} });
term.receive({ event: "term.lines" });
term.receive({ event: "term.retract" });
assert.equal(out.children.length, 0);
console.log("PASS: the page keeps at most LIMIT lines");

// the command slot: submit and history
term.submit("look"); term.submit("look"); term.submit("score"); term.submit(""); term.submit(null);
assert.deepEqual(take(), [["term.command", { text: "look" }], ["term.command", { text: "look" }],
  ["term.command", { text: "score" }], ["term.command", { text: "" }], ["term.command", { text: "" }]]);
assert.equal(term.history("up", "draft"), "score");
assert.equal(term.history("up", "score"), "look", "repeats are stored once");
assert.equal(term.history("up", "look"), "look", "stops at the oldest");
assert.equal(term.history("down", "look"), "score");
assert.equal(term.history("down", "score"), "draft", "back to the draft");
assert.equal(term.history("down", "draft"), "draft");
for (let i = 0; i < 120; i++) term.submit("cmd" + i);
take();
let value = "";
for (let i = 0; i < 200; i++) value = term.history("up", value);
assert.equal(value, "cmd20", "history keeps 100 commands");
console.log("PASS: submit sends; up/down walk the history");

// secret input after a password prompt: never kept in history
secrets = [];
term.receive({ event: "term.secret", on: true });
assert.equal(term.isSecret(), true);
term.submit("hunter2");
assert.deepEqual(take(), [["term.command", { text: "hunter2" }]]);
term.receive({ event: "term.secret", on: false });
assert.notEqual(term.history("up", ""), "hunter2", "a password never enters the history");
term.receive({ event: "term.reset", lines: [null], secret: true });
assert.deepEqual(secrets, [true, false, true]);
term.onSecret = null;
term.receive({ event: "term.secret", on: false });
assert.equal(term.isSecret(), false);
console.log("PASS: the deck learns when to hide the input; a password is never kept");

// messages that are not the terminal's
assert.equal(term.receive(null), false);
assert.equal(term.receive({ event: "room" }), false);
console.log("PASS: other messages are left to the deck");

// the plugin's own messages are notes: marked, plain, and they leave the game's colour alone
term.receive({ event: "term.reset", lines: [{ id: 1, text: `${ESC}[32mgreen` }], secret: false });
term.receive({ event: "term.lines", lines: [{ id: 2, text: "LOTJ layout · the whole deck on screen", kind: "note" }, { id: 3, text: "still" }] });
assert.ok(out.children[1].classList.contains("note"));
assert.equal(out.children[1].children[0].textContent, "LOTJ layout · the whole deck on screen");
assert.ok(!out.children[1].children[0].style.color, "a note has no game colour");
assert.equal(out.children[2].children[0].style.color, out.children[0].children[0].style.color, "the game colour carries past it");
console.log("PASS: plugin notes show in the RP LOG");

{ // Lines with no scrollback first (the page loaded after Lua posted it): ask for it once.
  const w = sandbox(markup);
  widgetScript.run(LUA, w);
  w.posted.splice(0);
  w.LotjTerminal.receive({ event: "term.lines", lines: [{ id: 331, text: "late" }] });
  assert.deepEqual(w.posted.splice(0), [["term.ready", {}]], "the scrollback is asked for again");
  w.LotjTerminal.receive({ event: "term.lines", lines: [{ id: 332, text: "later" }] });
  assert.deepEqual(w.posted.splice(0), [], "only once");
  w.LotjTerminal.receive({ event: "term.reset", lines: [{ id: 1, text: "old" }], secret: false });
  w.LotjTerminal.receive({ event: "term.lines", lines: [{ id: 333, text: "next" }] });
  assert.deepEqual(w.posted.splice(0), [], "after a reset nothing is missing");
  console.log("PASS: an RP LOG that missed its scrollback asks for it");
}

{ // DECK-29: an echo's outcome colours it and its hover is the game's answer
  const w = sandbox(markup);
  widgetScript.run(LUA, w);
  const t = w.LotjTerminal, o = w.document.getElementById("lotj-term-out");
  const seen = [];
  t.onOutcome = (row, line) => seen.push([row.getAttribute("data-id"), line.outcome]);
  t.receive({ event: "term.reset", lines: [
    { id: 1, text: "get", kind: "echo", outcome: "incomplete", answer: "Get what?" },
    { id: 2, text: "Get what?" },
    { id: 3, text: "save", kind: "echo" },
    { id: 4, text: "odd", kind: "echo", outcome: "weird" },
  ], secret: false });
  assert.ok(o.children[0].classList.contains("out-incomplete"));
  assert.equal(o.children[0].getAttribute("title"), "Get what?");
  assert.equal(o.children[0].getAttribute("data-answer"), "Get what?");
  assert.ok(!o.children[2].classList.contains("out-ok"), "no outcome yet: plain echo");
  assert.equal(o.children[3].getAttribute("data-answer"), null, "an unknown outcome is ignored");
  t.receive({ event: "term.outcome", id: 3, outcome: "ok", answer: "" });
  assert.ok(o.children[2].classList.contains("out-ok"));
  assert.equal(o.children[2].getAttribute("title"), null, "no answer: no default hover");
  assert.equal(o.children[2].getAttribute("data-answer"), "");
  t.receive({ event: "term.outcome", id: 3, outcome: "fail", answer: "Huh?" });
  assert.deepEqual(o.children[2].className.split(" ").filter(c => c.startsWith("out-")), ["out-fail"], "one outcome class");
  assert.equal(t.receive({ event: "term.outcome", id: 99, outcome: "ok" }), true, "a gone row is fine");
  t.receive({ event: "term.lines", lines: [{ id: 5, text: "x", kind: "echo", outcome: "ok", answer: 7 }] });
  assert.equal(o.children[4].getAttribute("data-answer"), "", "a non-text answer is none");
  assert.deepEqual(seen, [["1", "incomplete"], ["3", "ok"], ["3", "fail"], ["5", "ok"]]);
  console.log("PASS: echoes take their outcome colour and the answer as hover");
}

{ // DECK-28: silent key commands merged into one echo line
  const w = sandbox(markup);
  widgetScript.run(LUA, w);
  const t = w.LotjTerminal, o = w.document.getElementById("lotj-term-out");
  t.receive({ event: "term.reset", lines: [{ id: 1, text: "north", kind: "echo", outcome: "ok", answer: "" }], secret: false });
  o.children[0].setAttribute("data-time", "09:05");
  t.receive({ event: "term.echo", id: 1, text: "north · north" });
  assert.equal(o.children[0].children.map(s => s.textContent).join(""), "> north · north");
  assert.equal(o.children[0].getAttribute("data-time"), "09:05", "the row keeps its decorations");
  assert.ok(o.children[0].classList.contains("out-ok"));
  assert.equal(t.receive({ event: "term.echo", id: 9, text: "gone" }), true, "a gone row is fine");
  console.log("PASS: a merged echo line shows every key command");
}

{ // live 2026-12-03: PRACTICE's fixed 79-column table must not wrap
  const w = sandbox(markup);
  widgetScript.run(LUA, w);
  const t = w.LotjTerminal, o = w.document.getElementById("lotj-term-out");
  t.receive({ event: "term.reset", secret: false, lines: [
    { id: 1, text: "------------------------------------Skills ------------------------------------" },
    { id: 2, text: "                 aid  20%                   beg  20%                  call  20%" },
    { id: 3, text: "            blasters  20%          vibro-blades  20%" },
    { id: 4, text: "To see a shorter practice list, type PRACTICE <class name>." },
    { id: 5, text: "aid   20%", kind: "echo" },
    { id: 6, text: "Han Solo says 'Punch it.'" },
  ] });
  assert.deepEqual(o.children.map(r => r.classList.contains("pre")), [true, true, true, false, false, false]);
  console.log("PASS: game table rows keep their columns");
}
