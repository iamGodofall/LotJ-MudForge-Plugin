// I18N-04: the offline translator (Mozilla's Bergamot, WASM) in the RP LOG
// page: used only when the player turned it on and the browser has no
// translator of its own (or its own is unavailable), started once, its states
// told to Lua; the worker body runs here against a fake engine, cache and CDN.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const widgetScript = require("./support/widget_script.js");
const { sandbox } = require("./support/mini_dom.js");

const LUA = "src/adapters/ui/lotj-terminal.lua";
const markup = /local MARKUP = \[==\[([\s\S]*?)\]==\]/.exec(fs.readFileSync(LUA, "utf8"))[1];
const settle = () => new Promise(resolve => setImmediate(resolve));
const drain = async () => { for (let i = 0; i < 12; i++) await settle(); };
const sentOf = (w, event) => w.posted.filter(p => p[0] === event).map(p => p[1]);

// page(options): a page with a fake Worker that answers as Bergamot would.
function page(options = {}) {
  const w = sandbox(markup);
  const workers = [];
  if (options.translator) w.Translator = options.translator;
  if (options.worker !== false) {
    w.Blob = class { constructor(parts, opts) { this.parts = parts; this.type = opts.type; } };
    w.URL = { createObjectURL: blob => { workers.blob = blob; return "blob:lotj"; } };
    w.Worker = class {
      constructor(url) { this.url = url; workers.push(this); }
      postMessage(message) {
        setImmediate(() => {
          const fails = message.name === "init" ? options.initFails : message.args.text === "bad";
          this.onmessage({ data: fails ? { id: message.id, error: "broken" }
            : { id: message.id, result: message.name === "init" ? true : message.args.to.toUpperCase() + ":" + message.args.text } });
        });
      }
      terminate() { this.dead = true; }
    };
  }
  widgetScript.run(LUA, w);
  w.posted.splice(0);
  w.workers = workers;
  return w;
}

(async () => {
  { // no translator in the browser, the switch on: Bergamot downloads now and translates both ways
    const w = page(), t = w.LotjTerminal, tr = w.LotjTranslate;
    assert.equal(tr.engine(), "none", "off: nothing");
    assert.equal(w.LotjBergamot.SIZE_MB, 73);
    t.receive({ event: "term.tr", on: true, bergamot: true });
    assert.equal(tr.engine(), "bergamot");
    assert.equal(w.workers.length, 1, "the download starts when the player turns it on");
    assert.equal(w.workers[0].url, "blob:lotj");
    assert.ok(w.workers.blob.parts[0].includes("bergamot-translator-worker.js"), "the worker carries the engine's address");
    await drain();
    assert.deepEqual(sentOf(w, "term.trState"), [{ state: "bergamot.loading" }, { state: "bergamot.ready" }]);
    t.receive({ event: "term.lines", lines: [{ id: 1, text: "Hello there" }] });
    t.receive({ event: "term.translate", id: 7, text: "Oi" });
    await drain();
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 7, text: "EN:Oi" }]);
    const row = w.document.getElementById("lotj-term-out").children[0];
    assert.equal(row.children[row.children.length - 1].textContent, "PT:Hello there");
    assert.equal(w.workers.length, 1, "one worker for every line");
    t.receive({ event: "term.translate", id: 8, text: "bad" });
    await drain();
    assert.deepEqual(sentOf(w, "term.translated")[1], { id: 8, error: "failed" });
    t.receive({ event: "term.tr", on: false, bergamot: true });
    assert.equal(tr.engine(), "none", "translation off: the switch rests");
    console.log("PASS: with the switch on and no browser translator, Bergamot downloads and translates");
  }

  { // the download fails: told, nothing sent, the worker ends; a later line tries again
    const w = page({ initFails: true }), t = w.LotjTerminal;
    t.receive({ event: "term.tr", on: true, bergamot: true });
    t.receive({ event: "term.translate", id: 1, text: "Oi" });
    await drain();
    assert.deepEqual(sentOf(w, "term.trState"), [{ state: "bergamot.loading" }, { state: "bergamot.failed" }]);
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 1, error: "download" }]);
    assert.ok(w.workers[0].dead);
    t.receive({ event: "term.translate", id: 2, text: "Oi" });
    await drain();
    assert.equal(w.workers.length, 2, "tried again");
    console.log("PASS: a failed download is told and tried again later");
  }

  { // the browser's translator is unavailable (or hangs): Bergamot takes over, only when on
    const chrome = { availability: () => "unavailable", create: () => Promise.reject(new Error("no")) };
    let w = page({ translator: chrome });
    w.LotjTerminal.receive({ event: "term.tr", on: true });
    w.LotjTerminal.receive({ event: "term.translate", id: 1, text: "Oi" });
    await drain();
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 1, error: "unavailable" }], "off: nothing is downloaded");
    assert.equal(w.workers.length, 0);
    w = page({ translator: chrome });
    w.LotjTerminal.receive({ event: "term.tr", on: true, bergamot: true });
    assert.equal(w.workers.length, 0, "a browser translator: no download until it fails");
    assert.equal(w.LotjTranslate.engine(), "translator");
    w.LotjTerminal.receive({ event: "term.translate", id: 1, text: "Oi" });
    await drain();
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 1, text: "EN:Oi" }]);
    assert.equal(w.LotjTranslate.engine(), "bergamot");
    // the browser's own failing another way is not handed over
    w = page({ translator: { availability: () => "available", create: () => Promise.reject(new Error("no")) } });
    w.LotjTerminal.receive({ event: "term.tr", on: true, bergamot: true });
    w.LotjTerminal.receive({ event: "term.translate", id: 1, text: "Oi" });
    await drain();
    assert.deepEqual(sentOf(w, "term.translated"), [{ id: 1, error: "failed" }]);
    assert.equal(w.workers.length, 0);
    // a browser with no Worker or WebAssembly: on changes nothing
    w = page({ worker: false });
    w.LotjTerminal.receive({ event: "term.tr", on: true, bergamot: true });
    assert.equal(w.LotjTranslate.engine(), "none");
    assert.deepEqual(sentOf(w, "term.trState"), [{ state: "unavailable" }]);
    console.log("PASS: Bergamot takes over an unavailable browser translator, only when on");
  }

  { // use("bergamot"): the quality bench runs the same set through each engine
    const w = page({ translator: { availability: () => "available",
      create: () => Promise.resolve({ translate: text => Promise.resolve("chrome:" + text) }) } });
    const tr = w.LotjTranslate;
    assert.equal(await tr.outgoing("say", "Oi"), "chrome:Oi");
    tr.use("bergamot");
    assert.equal(tr.engine(), "bergamot");
    assert.equal(await tr.outgoing("say", "Oi"), "EN:Oi", "the cache is cleared with the engine");
    tr.use(null);
    assert.equal(tr.engine(), "translator");
    assert.equal(await tr.outgoing("say", "Oi"), "chrome:Oi");
    console.log("PASS: the bench can pick the engine");
  }

  { // the worker body: engine and models from the cache or the CDN, GEMM fallbacks, translate
    const w = page();
    const config = w.LotjBergamot.CONFIG;
    const fetched = [], store = new Map(), out = [];
    let made = 0;
    const response = (url, ok = true) => ({ ok, status: ok ? 200 : 404, url,
      clone() { return response(url, ok); }, arrayBuffer: () => Promise.resolve(new Uint8Array([1, 2, 3]).buffer) });
    const self = {
      caches: {},
      postMessage: message => out.push(JSON.parse(JSON.stringify(message))),
    };
    const vm = {
      self, caches: { open: name => { assert.equal(name, "lotj-bergamot-v2"); return Promise.resolve({
        match: url => Promise.resolve(store.get(url)),
        put: (url, value) => { store.set(url, value); return Promise.resolve(); } }); } },
      fetch: url => { fetched.push(url); return Promise.resolve(response(url, !url.includes("missing"))); },
      WebAssembly: { instantiate: (wasm, info) => {
        assert.equal(wasm.byteLength, 3);
        self.gemm = info.wasm_gemm;
        return Promise.resolve({ instance: { made: ++made } });
      } },
      importScripts: url => {
        assert.equal(url, config.engine + "bergamot-translator-worker.js");
        const M = self.Module;
        assert.equal(JSON.stringify(M.instantiateWasm({ env: {} }, instance => { self.instance = instance; })), "{}");
        setImmediate(() => {
          M.asm = { int8PrepareAFallback: (a, b) => a + b };
          class Vector { constructor() { this.items = []; } push_back(x) { this.items.push(x); } delete() { this.gone = true; } }
          M.AlignedMemory = class { constructor(size, align) { this.size = size; this.align = align; }
            getByteArrayView() { return { set: bytes => { this.bytes = bytes.length; } }; } };
          M.AlignedMemoryList = Vector; M.VectorString = Vector; M.VectorResponseOptions = Vector;
          M.TranslationModel = class { constructor(cfg, model, lex, vocabs) {
            assert.ok(cfg.includes("gemm-precision: int8shiftAlphaAll"));
            this.aligns = [model.align, lex.align, vocabs.items[0].align]; } };
          M.BlockingService = class { translate(model, input, options) {
            assert.equal(JSON.stringify(options.items[0]), JSON.stringify({ alignment: false, html: false, qualityScores: false }));
            return { get: () => ({ getTranslatedText: () => "T:" + input.items[0] }), delete() {} }; } };
          M.onRuntimeInitialized();
        });
      },
    };
    Object.assign(w, vm);
    w.LotjBergamot.body(config);
    const ask = data => { self.onmessage({ data }); return drain(); };
    await ask({ id: 1, name: "init" });
    assert.deepEqual(out[0], { id: 1, result: true });
    assert.equal(self.gemm.int8_prepare_a(2, 3), 5, "a GEMM import calls the engine's fallback");
    assert.equal(fetched.length, 7, "the engine and six model files");
    assert.ok(fetched.includes(config.models + config.files.pten.model));
    await ask({ id: 2, name: "translate", args: { text: "Oi", from: "pt", to: "en" } });
    assert.deepEqual(out[1], { id: 2, result: "T:Oi" });
    assert.equal(fetched.length, 7, "loaded once");
    await ask({ id: 3, name: "translate", args: { text: "Oi", from: "de", to: "en" } });
    assert.deepEqual(out[2], { id: 3, error: "no model deen" });
    assert.equal(made, 1, "the engine starts once");

    // a second worker: the files come from the cache, not the CDN
    const before = fetched.length;
    delete self.Module;
    w.LotjBergamot.body(config);
    await ask({ id: 4, name: "translate", args: { text: "Hi", from: "en", to: "pt" } });
    assert.deepEqual(out[3], { id: 4, result: "T:Hi" });
    assert.equal(fetched.length, before, "all from the cache");

    // no Cache API, a file missing on the CDN: the error goes back
    self.caches = undefined;
    w.LotjBergamot.body(Object.assign({}, config, { engine: config.engine.replace("worker/", "missing/") }));
    await ask({ id: 5, name: "init" });
    assert.deepEqual(out[4], { id: 5, error: "download 404" });
    console.log("PASS: the worker loads the engine and models once, from the cache when it can");
  }
})().catch(error => { console.error(error); process.exit(1); });
