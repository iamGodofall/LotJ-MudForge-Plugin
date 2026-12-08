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
env.ResizeObserver = class { constructor(fn) { env.resized = fn; } observe(el) { env.observed = el; } };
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
// UI-18 (live 2026-12-07): the game sends almost every colour bold (&W is 1;37), so a bold
// weight on top of the bright colour made the whole log bold. Bold is the bright colour
// (as in xterm); text stays bold only when no basic colour shows it.
assert.equal(parsed.segments[0].style.fontWeight, undefined, "bold red is bright, not heavier");
assert.equal(parse(`${ESC}[1mB`, fresh()).segments[0].style.fontWeight, "bold", "bold without a colour stays bold");
assert.equal(parse(`${ESC}[1;38;5;196mB`, fresh()).segments[0].style.fontWeight, "bold", "a 256 colour has no bright form: bold");
assert.equal(parse(`${ESC}[1;91mB`, fresh()).segments[0].style.fontWeight, "bold", "an already bright colour stays bold");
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

{ // Live 2026-12-08: the canopy opened over the RP LOG and the log stopped at an old line.
  // A log that was at its end stays at its end when its box shrinks; one scrolled up stays put.
  assert.equal(env.observed, out, "the RP LOG watches its own size");
  const scrolled = () => (out.listeners.scroll || []).forEach(fn => fn());
  out.clientHeight = 100; out.scrollHeight = 500; out.scrollTop = 400; scrolled();
  out.clientHeight = 60; env.resized();
  assert.equal(out.scrollTop, 500, "at the end before the canopy opened: still at the end");
  out.clientHeight = 100; out.scrollTop = 120; scrolled();
  out.clientHeight = 60; env.resized();
  assert.equal(out.scrollTop, 120, "scrolled up to read: stays where the player left it");
  out.scrollTop = 0; out.clientHeight = 100; out.scrollHeight = 500;
  console.log("PASS: the RP LOG stays at its end when the canopy opens over it");
}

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

// I18N-04: on-device translation (a fake Chrome Translator API).
(async () => {
  const settle = () => new Promise(resolve => setImmediate(resolve));
  const drain = async () => { for (let i = 0; i < 6; i++) await settle(); };
  function fakeTranslator(options = {}) {
    const calls = [];
    return { calls,
      availability: pair => options.state || "available",
      create: pair => options.createFails ? Promise.reject(new Error("no")) : Promise.resolve({
        translate: text => {
          calls.push(text);
          if (options.throws) return Promise.reject(new Error("bad"));
          return Promise.resolve(pair.targetLanguage === "pt" ? "PT:" + text : "EN:" + text);
        },
      }) };
  }
  function page(translator) {
    const w = sandbox(markup);
    if (translator) w.Translator = translator;
    widgetScript.run(LUA, w);
    w.posted.splice(0);
    return w;
  }
  const PHRASES = { "Huh?": "Hã?" };
  const sentOf = (w, event) => w.posted.filter(p => p[0] === event).map(p => p[1]);

  { // game lines show in Portuguese; the original is the hover and a click away
    const fake = fakeTranslator();
    const w = page(fake), t = w.LotjTerminal, o = w.document.getElementById("lotj-term-out");
    assert.equal(w.LotjTranslate.engine(), "translator");
    t.receive({ event: "term.reset", secret: false, lines: [{ id: 1, text: "Before translating" }] });
    t.receive({ event: "term.tr", on: true, phrases: PHRASES });
    t.receive({ event: "term.lines", lines: [{ id: 2, text: "Han Solo says 'Punch it.'" }, { id: 3, text: "Huh?" },
      { id: 4, text: "--" }, { id: 5, text: "look", kind: "echo" }, { id: 6, text: "Han Solo says 'Punch it.'" },
      { id: 7, text: "Gone soon" }] });
    t.receive({ event: "term.retract", ids: [7] });
    await drain();
    const row = id => o.children.find(r => r.getAttribute("data-id") === String(id));
    assert.ok(!row(1).classList.contains("tr"), "lines before stay as they were");
    assert.ok(row(2).classList.contains("tr"));
    assert.equal(row(2).children[row(2).children.length - 1].textContent, "PT:Han Solo says 'Punch it.'");
    assert.equal(row(2).getAttribute("title"), "Han Solo says 'Punch it.'", "the original on hover");
    assert.equal(row(3).children[row(3).children.length - 1].textContent, "Hã?", "a fixed phrase");
    assert.ok(!row(4).classList.contains("tr") && !row(5).classList.contains("tr"), "no letters, or an echo: as is");
    assert.ok(row(6).classList.contains("tr"));
    assert.deepEqual(fake.calls, ["Han ZX0Q says 'Punch it.'", "Gone soon"], "the same line comes from the cache");
    row(2).dispatch("click");
    assert.ok(row(2).classList.contains("orig"));
    row(2).dispatch("click");
    assert.ok(!row(2).classList.contains("orig"));
    const stats = w.LotjTranslate.stats();
    assert.equal(stats.done, 2);
    assert.equal(stats.queued, 0);
    // typed text, in English, ahead of the game lines
    t.receive({ event: "term.translate", id: 4, text: "Oi" });
    await drain();
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 4, text: "EN:Oi" }]);
    // a translation equal to the line changes nothing
    w.LotjTranslate.phrases({ "Same": "Same" });
    t.receive({ event: "term.lines", lines: [{ id: 8, text: "Same" }] });
    w.LotjTranslate.phrases(null);
    await drain();
    assert.ok(!row(8).classList.contains("tr"));
    console.log("PASS: game lines show in Portuguese with the original a hover or click away");
  }

  { // no translator: told once; typed text answers "unavailable"
    const w = page(null), t = w.LotjTerminal;
    assert.equal(w.LotjTranslate.engine(), "none");
    t.receive({ event: "term.tr", on: true });
    t.receive({ event: "term.tr", on: true });
    t.receive({ event: "term.lines", lines: [{ id: 1, text: "Hello there" }] });
    t.receive({ event: "term.translate", id: 1, text: "Oi" });
    await drain();
    assert.deepEqual(sentOf(w, "term.trState"), [{ state: "unavailable" }]);
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 1, error: "unavailable" }]);
    console.log("PASS: with no translator the page says so once");
  }

  { // the language pack needs a click: told, and a click downloads it
    const fake = fakeTranslator({ state: "downloadable", createFails: true });
    const w = page(fake), t = w.LotjTerminal;
    t.receive({ event: "term.tr", on: true });
    t.receive({ event: "term.lines", lines: [{ id: 1, text: "Hello there" }] });
    t.receive({ event: "term.translate", id: 1, text: "Oi" });
    await drain();
    assert.deepEqual(sentOf(w, "term.trState"), [{ state: "download" }]);
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 1, error: "download" }]);
    fake.create = pair => Promise.resolve({ translate: text => Promise.resolve("ok:" + text) });
    w.document.dispatch("pointerdown");
    w.document.dispatch("keydown");
    await drain();
    t.receive({ event: "term.translate", id: 2, text: "Oi" });
    await drain();
    assert.deepEqual(sentOf(w, "term.translated")[1], { id: 2, text: "ok:Oi" });
    console.log("PASS: a click downloads the language pack");
  }

  { // availability "unavailable", a failed create, a failing translate, a burst over the queue
    let w = page(fakeTranslator({ state: "unavailable" }));
    w.LotjTerminal.receive({ event: "term.translate", id: 1, text: "Oi" });
    await drain();
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 1, error: "unavailable" }]);
    w = page(fakeTranslator({ createFails: true }));
    w.LotjTerminal.receive({ event: "term.translate", id: 1, text: "Oi" });
    await drain();
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 1, error: "failed" }]);
    assert.equal(await w.LotjTranslate.prepare(), false);
    w = page(fakeTranslator({ throws: true }));
    w.LotjTerminal.receive({ event: "term.tr", on: true });
    w.LotjTerminal.receive({ event: "term.lines", lines: [{ id: 1, text: "Hello there" }] });
    await drain();
    assert.deepEqual(sentOf(w, "term.trState"), [{ state: "failed" }]);
    w = page(fakeTranslator());
    const lines = [];
    for (let i = 0; i < 205; i++) lines.push({ id: i + 1, text: "Blaster bolt " + i });
    w.LotjTerminal.receive({ event: "term.tr", on: true });
    w.LotjTerminal.receive({ event: "term.lines", lines });
    w.LotjTerminal.receive({ event: "term.translate", id: 1, text: "Fogo" });
    assert.equal(w.LotjTranslate.stats().dropped, 5, "a burst keeps the newest lines");
    await drain();
    for (let i = 0; i < 40; i++) await drain();
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 1, text: "EN:Fogo" }]);
    assert.equal(sentOf(w, "term.trState").length, 0, "dropped lines are not an error");
    console.log("PASS: translator failures and bursts");
  }
  { // live 2026-12-03 (Electron): availability() never answers; a translate may hang too
    const timers = [];
    const fake = { availability: () => new Promise(() => {}), create: () => Promise.reject(new Error("no")) };
    const w = sandbox(markup);
    w.Translator = fake;
    w.setTimeout = (fn, ms) => { timers.push({ fn, ms }); return timers.length; };
    w.clearTimeout = id => { timers[id - 1].cleared = true; };
    widgetScript.run(LUA, w);
    w.posted.splice(0);
    w.LotjTerminal.receive({ event: "term.tr", on: true });
    w.LotjTerminal.receive({ event: "term.translate", id: 1, text: "Oi" });
    await drain();
    assert.equal(timers[0].ms, 5000);
    timers[0].fn();
    await drain();
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 1, error: "unavailable" }], "a hung engine counts as none");
    // an engine that answers, then a translate that hangs: the line fails, the queue goes on
    const later = [];
    const v = sandbox(markup);
    v.Translator = { availability: () => "available",
      create: () => Promise.resolve({ translate: text => text === "hang" ? new Promise(() => {})
        : text === "bad" ? Promise.reject(new Error("bad")) : Promise.resolve("EN:" + text) }) };
    v.setTimeout = (fn, ms) => { later.push({ fn, ms }); return later.length; };
    v.clearTimeout = id => { later[id - 1].cleared = true; };
    widgetScript.run(LUA, v);
    v.posted.splice(0);
    v.LotjTerminal.receive({ event: "term.translate", id: 2, text: "hang" });
    v.LotjTerminal.receive({ event: "term.translate", id: 3, text: "Oi" });
    await drain();
    assert.ok(later[0].cleared, "an engine that answers clears its timer");
    later.find(each => each.ms === 10000).fn();
    await drain();
    assert.deepEqual(sentOf(v, "term.translated"), [{ id: 2, error: "failed" }, { id: 3, text: "EN:Oi" }]);
    v.LotjTerminal.receive({ event: "term.translate", id: 4, text: "bad" });
    await drain();
    assert.deepEqual(sentOf(v, "term.translated")[2], { id: 4, error: "failed" });
    console.log("PASS: a hung translator times out and the queue goes on");
  }
  { // I18N-05: protected terms and names never reach the translator
    const seen = [];
    const w = page({ availability: () => "available", create: () => Promise.resolve({ translate: text => {
      seen.push(text);
      return Promise.resolve(text.includes("lose") ? "lost the marks" : "EN:" + text);
    } }) });
    const tr = w.LotjTranslate;
    let m = JSON.parse(JSON.stringify(tr.mask("Oi Ana, o Jedi pegou o blaster.")));
    assert.deepEqual(m, { text: "Oi ZX0Q, o ZX1Q pegou o blaster.", kept: ["Ana", "Jedi"] }, "names mid-sentence, without a list");
    w.LotjTerminal.receive({ event: "term.tr", on: false, phrases: {}, terms: { keep: ["blaster", "Mos Eisley", "", 7, "a.b"] } });
    m = JSON.parse(JSON.stringify(tr.mask("Blaster bolts hit Han in mos eisley; a.b and axb.")));
    assert.equal(m.text, "ZX1Q bolts hit ZX0Q in ZX2Q; ZX3Q and axb.", "listed terms in any case, whole words, regex-safe");
    assert.deepEqual(m.kept, ["Han", "Blaster", "mos eisley", "a.b"]);
    assert.equal(tr.unmask("ZX1Q hits ZX0Q in ZX2Q; ZX3Q", m.kept), "Blaster hits Han in mos eisley; a.b");
    assert.equal(tr.unmask("hits Han", m.kept), null, "a lost mark");
    assert.equal(tr.unmask("ZX0Q ZX0Q", ["Han"]), null, "a doubled mark");
    w.LotjTerminal.receive({ event: "term.translate", id: 1, text: "Oi Ana" });
    w.LotjTerminal.receive({ event: "term.translate", id: 2, text: "lose Ana" });
    await drain();
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 1, text: "EN:Oi Ana" }, { id: 2, text: "lost the marks" }]);
    assert.deepEqual(seen, ["Oi ZX0Q", "lose ZX0Q", "lose Ana"], "a lost mark: the text again, unmasked");
    tr.terms(null);
    assert.equal(tr.mask("the blaster").text, "the blaster", "no list, no terms");
    console.log("PASS: protected terms and names stay as written");

    // From Portuguese: chat abbreviations, laughs and Star Wars words first (quality set, 2026-12-03)
    tr.terms(["blaster"], { "República": "Republic", "Força": "Force", "hiperpropulsor": "hyperdrive" }, { "tô": "estou", "vc": "você" });
    m = JSON.parse(JSON.stringify(tr.mask("Tô aqui, vc viu? A República e a Força kkkkk rs, a força do hiperpropulsor", "pt")));
    assert.equal(m.text, "estou aqui, você viu? A ZX0Q e a ZX1Q haha haha, a força do ZX2Q");
    assert.deepEqual(m.kept, ["Republic", "Force", "hyperdrive"], "case counts: força (strength) is not the Force");
    assert.equal(tr.mask("A República", "en").text, "A ZX0Q", "from English: a capitalised word is a name");
    tr.terms(["blaster"], null, null);
    assert.equal(tr.mask("tô kkk", "pt").text, "tô haha", "no tables, only the laugh");
    // an emote goes with a subject that comes off after
    seen.length = 0;
    w.LotjTerminal.receive({ event: "term.translate", id: 3, text: "sorri", command: "emote" });
    await drain();
    assert.deepEqual(seen, ["Ele sorri"]);
    assert.deepEqual(sentOf(w, "term.translated")[2], { id: 3, text: "EN:Ele sorri" }, "no English subject: as it came");
    w.Translator = { availability: () => "available", create: () => Promise.resolve({ translate: () => Promise.resolve("She smiles") }) };
    const fresh = page(w.Translator);
    fresh.LotjTerminal.receive({ event: "term.translate", id: 4, text: "sorri", command: "emote" });
    await drain();
    assert.deepEqual(sentOf(fresh, "term.translated"), [{ id: 4, text: "smiles" }]);
    console.log("PASS: Portuguese chat, Star Wars words and emotes are read before translating");
  }
})().catch(error => { console.error(error); process.exit(1); });
