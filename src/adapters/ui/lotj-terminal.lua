-- lotj-terminal.lua
-- Own terminal component: the game's scrollback (ANSI colours parsed in the
-- page: 16, 256 and truecolour) for the deck's centre panel. It is not a
-- window: the deck (src/adapters/ui/lotj-deck.lua) puts `css`, `markup` and
-- `script` in its own page, forwards the "term.*" page messages to
-- `handle(event, data)`, and gives `attach(post)` its window's post.
-- The deck owns the command slot; its page calls
--   LotjTerminal.submit(text)            Enter: posts term.command, keeps history
--   LotjTerminal.history("up"|"down", current) -> text for the input
--   LotjTerminal.receive(message) -> true for a "term.*" message it took
--   LotjTerminal.onSecret = function(on)  password prompt: hide the input
--   LotjTerminal.onOutcome = function(row, line)  DECK-29: an echo got its
--     outcome (row classes out-ok / out-incomplete / out-fail, data-answer);
--     the default hover is the answer itself
-- Lines come from the use case (src/application/terminal.lua) in batches;
-- each has an id so the room panel can take back a description it
-- recognises only after Room.Info. Lines a "line" subscriber hides never
-- reach it. Theme: the neutral console: amber on #0a0804.
-- I18N-04: LotjTranslate translates on the device (Chrome's Translator API;
-- none elsewhere): with "term.tr" on, each game line shows in Portuguese (the
-- fixed phrases first, then the translator, cached) with the original on hover
-- or a click; "term.translate" { id, text, command } asks for a typed text in English
-- and the page answers "term.translated" { id, text | error }.

local MARKUP = [==[
<div class="lotj-term"><div id="lotj-term-out" class="lotj-term-out" data-scroll role="log" aria-live="off"></div></div>
]==]

local CSS = [==[
.lotj-term{--term-bg:#0a0804;--term-fg:#f0b13a;--term-hi:#ffe7b0;--term-edge:#5c574f;
  display:flex;flex-direction:column;min-height:0;height:100%;background:var(--term-bg);color:var(--term-fg)}
.lotj-term-out{flex:1;min-height:0;overflow-y:auto;overflow-x:hidden;padding:4px 8px;
  font:10px/13px "Share Tech Mono",Consolas,"Courier New",monospace;user-select:text;
  scrollbar-color:var(--term-edge) transparent}
.lotj-term-out .line{white-space:pre-wrap;word-break:break-all;min-height:13px}
/* A game table (PRACTICE, SLIST: 79 fixed columns) keeps its columns: no
   wrap, the font shrinks to fit 80 columns in the log's width. */
.lotj-term-out{container-type:inline-size}
.lotj-term-out .line.pre{white-space:pre;word-break:normal;overflow:hidden;
  font-size:clamp(6px,calc((100cqw - var(--pre-gutter,16px)) / 48),var(--pre-max,10px))}
.lotj-term-out .echo{color:var(--term-hi)}
/* DECK-29: the outcome never recolours the command; the deck draws it as a bar. */
.lotj-term-out .note{color:var(--term-dim,#8A8478);font-style:italic}
/* I18N-04: a translated game line; a click shows the original again. */
.lotj-term-out .line.tr > span{display:none}
.lotj-term-out .line.tr > .tr-text{display:inline}
.lotj-term-out .line.tr.orig > span{display:inline}
.lotj-term-out .line.tr.orig > .tr-text{display:none}
]==]

local SCRIPT = [==[<script>
// I18N-04: on-device translation. translate(text, from, to, urgent) -> Promise
// of the text; it fails with .kind "unavailable" (no translator on this
// device), "download" (the language pack needs a click to download), "failed"
// or "dropped" (a burst over QUEUE lines). One line at a time; urgent (typed)
// text jumps the queue. stats(): { done, ms, max, dropped, queued }.
// I18N-04: Mozilla's Bergamot translator (WASM) for a browser with no
// translator of its own (MudForge's desktop app, Safari), only after the
// player turns it on (lotj-set offline_translator on): about 73 MB, once, kept
// in the page's cache. The engine (@browsermt/bergamot-translator 0.4.9, from
// jsDelivr) runs in a worker made from body(); the pt<->en models (v2) come
// from Mozilla's model CDN (both answer CORS *).
var LotjBergamot = (function () {
  var CONFIG = {
    engine: "https://cdn.jsdelivr.net/npm/@browsermt/bergamot-translator@0.4.9/worker/",
    models: "https://firefox-settings-attachments.cdn.mozilla.net/main-workspace/translations-models/",
    files: {
      pten: { model: "6a2cb71f-cf08-431a-a4a2-22e450750408.bin", lex: "3a6531f9-2ab9-4164-852e-29d5242ceeaa.bin",
        vocab: "9f79e7dc-18ca-4ee7-ad79-2935e46b7d9a.spm" },
      enpt: { model: "357d1004-e004-4f93-bbb5-b6b90641e9b4.bin", lex: "c4192576-e76a-4edc-9346-1f90af10f6ae.bin",
        vocab: "e5688e52-a5c1-458b-9dbb-459fdcec0b7d.spm" },
    },
  };
  // body(config): the worker. Messages { id, name: "init" | "translate", args };
  // answers { id, result } or { id, error }.
  function body(config) {
    var GEMM = { int8_prepare_a: "int8PrepareAFallback", int8_prepare_b: "int8PrepareBFallback",
      int8_prepare_b_from_transposed: "int8PrepareBFromTransposedFallback",
      int8_prepare_b_from_quantized_transposed: "int8PrepareBFromQuantizedTransposedFallback",
      int8_prepare_bias: "int8PrepareBiasFallback", int8_multiply_and_add_bias: "int8MultiplyAndAddBiasFallback",
      int8_select_columns_of_b: "int8SelectColumnsOfBFallback" };
    var MARIAN = "beam-size: 1\nnormalize: 1.0\nword-penalty: 0\ncpu-threads: 0\ngemm-precision: int8shiftAlphaAll\n" // i18n-ok: engine config
      + "skip-cost: true\nalignment: soft\nquiet: true\nquiet-translation: true\nmax-length-break: 128\n"
      + "mini-batch-words: 1024\nworkspace: 128\nmax-length-factor: 2.0";
    var service = null, models = {}, started = null;
    // get(url): the file, from the cache after the first download.
    function get(url) {
      function download() {
        return fetch(url).then(function (response) {
          if (!response.ok) throw new Error("download " + response.status);
          return response;
        });
      }
      var found = self.caches ? caches.open("lotj-bergamot-v2").then(function (cache) {
        return cache.match(url).then(function (hit) {
          return hit || download().then(function (response) { return cache.put(url, response.clone()).then(function () { return response; }); });
        });
      }) : download();
      return found.then(function (response) { return response.arrayBuffer(); });
    }
    function init() {
      if (started) return started;
      started = get(config.engine + "bergamot-translator-worker.wasm").then(function (wasm) {
        return new Promise(function (resolve, reject) {
          self.Module = {
            instantiateWasm: function (info, accept) {
              var gemm = {};
              Object.keys(GEMM).forEach(function (name) {
                gemm[name] = function () { return self.Module.asm[GEMM[name]].apply(null, arguments); };
              });
              info = Object.assign({}, info, { wasm_gemm: gemm });
              WebAssembly.instantiate(wasm, info).then(function (made) { accept(made.instance); }, reject);
              return {};
            },
            onRuntimeInitialized: function () {
              service = new self.Module.BlockingService({ cacheSize: 0 });
              resolve(true);
            },
          };
          importScripts(config.engine + "bergamot-translator-worker.js");
        });
      });
      return started;
    }
    function memory(buffer, align) {
      var made = new self.Module.AlignedMemory(buffer.byteLength, align);
      made.getByteArrayView().set(new Int8Array(buffer));
      return made;
    }
    function model(pair) {
      var files = config.files[pair];
      if (!files) return Promise.reject(new Error("no model " + pair));
      if (!models[pair]) {
        models[pair] = Promise.all([get(config.models + files.model), get(config.models + files.lex), get(config.models + files.vocab)])
          .then(function (parts) {
            var vocabs = new self.Module.AlignedMemoryList();
            vocabs.push_back(memory(parts[2], 64));
            return new self.Module.TranslationModel(MARIAN, memory(parts[0], 256), memory(parts[1], 64), vocabs, null);
          });
      }
      return models[pair];
    }
    function translate(args) {
      return init().then(function () { return model(args.from + args.to); }).then(function (pair) {
        var input = new self.Module.VectorString(), options = new self.Module.VectorResponseOptions();
        input.push_back(args.text);
        options.push_back({ alignment: false, html: false, qualityScores: false });
        var responses = service.translate(pair, input, options);
        var text = responses.get(0).getTranslatedText();
        input.delete(); options.delete(); responses.delete();
        return text;
      });
    }
    self.onmessage = function (event) {
      var data = event.data;
      var work = data.name === "init" ? init().then(function () { return Promise.all([model("pten"), model("enpt")]); }).then(function () { return true; })
        : translate(data.args);
      work.then(function (result) { self.postMessage({ id: data.id, result: result }); },
        function (error) { self.postMessage({ id: data.id, error: String(error && error.message || error) }); });
    };
  }
  var worker = null, ready = null, calls = {}, last = 0;
  function supported() { return typeof Worker === "function" && typeof WebAssembly === "object" && typeof Blob === "function"; }
  function call(name, args) {
    return new Promise(function (resolve, reject) {
      last += 1;
      calls[last] = { resolve: resolve, reject: reject };
      worker.postMessage({ id: last, name: name, args: args });
    });
  }
  // start(): the worker, its engine and both models (the download, once).
  function start() {
    if (ready) return ready;
    var source = "(" + body.toString() + ")(" + JSON.stringify(CONFIG) + ");";
    worker = new Worker(URL.createObjectURL(new Blob([source], { type: "text/javascript" })));
    worker.onmessage = function (event) {
      var waiting = calls[event.data.id];
      delete calls[event.data.id];
      if (event.data.error) waiting.reject(new Error(event.data.error)); else waiting.resolve(event.data.result);
    };
    ready = call("init").catch(function (error) { ready = null; worker.terminate(); throw error; });
    return ready;
  }
  return { supported: supported, start: start, body: body, CONFIG: CONFIG, SIZE_MB: 73,
    translate: function (text, from, to) { return start().then(function () { return call("translate", { text: text, from: from, to: to }); }); } };
})();
var LotjTranslate = (function () {
  var CACHE = 500, QUEUE = 200;
  // waiting: the promise of a text already queued (a burst repeats lines).
  var cache = new Map(), phrases = {}, made = {}, queue = [], busy = false, waiting = {};
  var counts = { done: 0, ms: 0, max: 0, dropped: 0 };
  function now() { return typeof performance === "object" ? performance.now() : Date.now(); }
  function fail(kind) { var error = new Error(kind); error.kind = kind; return error; }
  // within(promise, ms, kind): fails with kind when promise has not settled in ms.
  // Live 2026-12-03 (Electron, Chrome 156): Translator exists but availability()
  // never answers; a hung engine must not hold the queue.
  var ASK_MS = 5000, LINE_MS = 10000;
  function within(promise, ms, kind) {
    if (typeof setTimeout !== "function") return promise;
    return new Promise(function (resolve, reject) {
      var timer = setTimeout(function () { reject(fail(kind)); }, ms);
      promise.then(function (value) { clearTimeout(timer); resolve(value); },
        function (error) { clearTimeout(timer); reject(error); });
    });
  }
  // I18N-05: protected words never reach the translator. Listed terms (any
  // case, whole words) and capitalised words in the middle of a sentence
  // (names) become marks ZX0Q, ZX1Q... and come back after; a translation that
  // lost a mark is done again without them.
  // From Portuguese, first: chat abbreviations become the plain word (tô ->
  // estou), and Star Wars words become their English (A República -> the
  // mark of "Republic"), so a capitalised Portuguese word is not kept as a name.
  var termRe = null, glossRe = null, chatRe = null, glossary = {}, chat = {};
  var NAME = /(?<=[^\s.!?:'"(]\s+)(?!ZX\d+Q)[A-ZÀ-Þ][\wÀ-ÿ'-]+/g;
  var LAUGH = /(^|[^\wÀ-ÿ])(k{3,}|rs)(?![\wÀ-ÿ])/gi;
  function pattern(list, flags) {
    var words = list.filter(function (word) { return typeof word === "string" && word; })
      .sort(function (a, b) { return b.length - a.length; })
      .map(function (word) { return word.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"); });
    return words.length ? new RegExp("(^|[^\\wÀ-ÿ])(" + words.join("|") + ")(?![\\wÀ-ÿ])", flags) : null;
  }
  // setTerms(keep, pt, abbreviations): keep: words held as written both ways;
  // pt: a Portuguese word -> its Star Wars English (case counts: "Força" is
  // the Force, "força" is strength); abbreviations: chat word -> plain word.
  function setTerms(keep, pt, abbreviations) {
    glossary = pt && typeof pt === "object" ? pt : {};
    chat = abbreviations && typeof abbreviations === "object" ? abbreviations : {};
    termRe = pattern(Array.isArray(keep) ? keep : [], "gi");
    glossRe = pattern(Object.keys(glossary), "g");
    chatRe = pattern(Object.keys(chat), "gi");
  }
  function mask(text, from) {
    var kept = [];
    function hold(word) { kept.push(word); return "ZX" + (kept.length - 1) + "Q"; }
    var out = text;
    if (from === "pt") {
      out = out.replace(LAUGH, function (all, lead) { return lead + "haha"; });
      if (chatRe) out = out.replace(chatRe, function (all, lead, word) { return lead + chat[word.toLowerCase()]; });
      if (glossRe) out = out.replace(glossRe, function (all, lead, word) { return lead + hold(glossary[word]); });
    }
    out = out.replace(NAME, hold);
    if (termRe) out = out.replace(termRe, function (all, lead, word) { return lead + hold(word); });
    return { text: out, kept: kept };
  }
  // unmask(text, kept): the words back in place, or null when a mark was lost.
  function unmask(text, kept) {
    for (var i = 0; i < kept.length; i++) {
      var parts = text.split("ZX" + i + "Q");
      if (parts.length !== 2) return null;
      text = parts.join(kept[i]);
    }
    return text;
  }
  // Engines: the browser's Translator (desktop Chrome); Bergamot (LotjBergamot)
  // when the player turned it on and the browser has none, or its own fails
  // as unavailable (MudForge's desktop app: availability() hangs).
  // use("bergamot") forces it (the quality bench); onState(state) hears
  // "bergamot.loading", "bergamot.ready" and "bergamot.failed".
  var offline = false, forced = null, api = { onState: null };
  function state(name) { if (typeof api.onState === "function") api.onState(name); }
  function chrome() { return typeof Translator === "function" || typeof Translator === "object"; }
  function canBergamot() { return (offline || forced === "bergamot") && LotjBergamot.supported(); }
  function engine() {
    if (forced === "bergamot" && canBergamot()) return "bergamot";
    if (chrome()) return "translator";
    return canBergamot() ? "bergamot" : "none";
  }
  var loading = null;
  function bergamot(from, to) {
    if (!loading) {
      state("bergamot.loading");
      loading = LotjBergamot.start().then(function () { state("bergamot.ready"); },
        function () { loading = null; state("bergamot.failed"); throw fail("download"); });
    }
    return loading.then(function () {
      return { translate: function (text) { return LotjBergamot.translate(text, from, to); } };
    });
  }
  function translator(from, to) {
    var key = from + ">" + to;
    if (made[key]) return made[key];
    var kind = engine();
    if (kind === "none") return Promise.reject(fail("unavailable"));
    if (kind === "bergamot") {
      made[key] = bergamot(from, to).catch(function (error) { delete made[key]; throw error; });
      return made[key];
    }
    var pair = { sourceLanguage: from, targetLanguage: to };
    made[key] = within(Promise.resolve(Translator.availability(pair)), ASK_MS, "unavailable").then(function (state) {
      if (state === "unavailable") throw fail("unavailable");
      return Translator.create(pair).catch(function () {
        delete made[key];
        throw fail(state === "available" ? "failed" : "download");
      });
    }).catch(function (error) {
      if (error.kind !== "unavailable" || !canBergamot()) throw error;
      delete made[key];
      forced = "bergamot";
      return translator(from, to);
    });
    return made[key];
  }
  // setOffline(on): the player's switch; with no Translator here the download starts now.
  function setOffline(on) {
    offline = on === true;
    if (offline && !chrome() && LotjBergamot.supported()) bergamot("pt", "en").catch(function () {});
  }
  function use(name) { forced = name === "bergamot" ? "bergamot" : null; made = {}; cache.clear(); }
  function remember(key, value) {
    cache.delete(key);
    cache.set(key, value);
    if (cache.size > CACHE) cache.delete(cache.keys().next().value);
  }
  function pump() {
    if (busy || !queue.length) return;
    busy = true;
    var job = queue.shift(), start = now();
    var masked = mask(job.text, job.from);
    translator(job.from, job.to).then(function (tool) {
      return within(tool.translate(masked.text), LINE_MS, "failed").then(function (out) {
        var back = unmask(out, masked.kept);
        return back !== null ? back : within(tool.translate(job.text), LINE_MS, "failed");
      });
    }).then(function (out) {
      var ms = now() - start;
      counts.done += 1; counts.ms += ms; counts.max = Math.max(counts.max, ms);
      remember(job.key, out);
      job.resolve(out);
    }, function (error) {
      job.reject(error && error.kind ? error : fail("failed"));
    }).then(function () { busy = false; pump(); });
  }
  function translate(text, from, to, urgent) {
    text = String(text);
    var key = from + ">" + to + ":" + text, fixed = to === "pt" && phrases[text.trim()];
    if (fixed) return Promise.resolve(fixed);
    if (cache.has(key)) { var hit = cache.get(key); remember(key, hit); return Promise.resolve(hit); }
    if (waiting[key]) return waiting[key];
    var promise = waiting[key] = new Promise(function (resolve, reject) {
      var job = { key: key, text: text, from: from, to: to, urgent: urgent === true, resolve: resolve, reject: reject };
      if (urgent) queue.unshift(job); else queue.push(job);
      // Over QUEUE (a combat burst): the oldest game line stays in English.
      if (queue.length > QUEUE) {
        counts.dropped += 1;
        queue.splice(queue.findIndex(function (each) { return !each.urgent; }), 1)[0].reject(fail("dropped"));
      }
      pump();
    });
    function done() { delete waiting[key]; }
    promise.then(done, done);
    return promise;
  }
  // prepare(): inside a click or key press, so a language pack may download.
  function prepare() {
    return Promise.all([translator("en", "pt"), translator("pt", "en")]).then(function () { return true; }, function () { return false; });
  }
  // outgoing(command, text): what a player wrote, in English. An emote is
  // third person in Portuguese ("sorri e acena"): it goes with a subject
  // ("Ele sorri e acena" -> "He smiles and waves") that comes off after. // i18n-ok
  var SUBJECT = /^(?:He|She|It)\s+/;
  function outgoing(command, text) {
    if (command !== "emote") return translate(text, "pt", "en", true);
    return translate("Ele " + text, "pt", "en", true).then(function (out) { return out.replace(SUBJECT, ""); }); // i18n-ok: the subject the translator needs, never shown
  }
  api.translate = translate; api.outgoing = outgoing; api.engine = engine; api.prepare = prepare;
  api.phrases = function (table) { phrases = table && typeof table === "object" ? table : {}; };
  api.terms = setTerms; api.mask = mask; api.unmask = unmask; api.offline = setOffline; api.use = use;
  api.stats = function () { return { done: counts.done, ms: counts.ms, max: counts.max, dropped: counts.dropped, queued: queue.length }; };
  return api;
})();
var LotjTerminal = (function () {
  var LIMIT = 2000, HISTORY = 100;
  // The terminal palette of the LOTJ theme (src/lotj.lua LOTJ_THEME.terminalColors);
  // default text and screen follow the neutral console.
  var PALETTE = ["#0d140a", "#ff5a45", "#8ff06a", "#ffb13b", "#5aa8ff", "#d58cff", "#5fe3d8", "#c8d8b8",
    "#5c6b52", "#ff8a78", "#c8ff8a", "#ffd27a", "#8cc4ff", "#e7b2ff", "#9ff3ea", "#f0ffe0"];
  var FOREGROUND = "#f0b13a", BACKGROUND = "#0a0804";
  var STEPS = [0, 95, 135, 175, 215, 255];
  // CSI (any final letter), OSC (ended by BEL or ST) and two-character escapes.
  var ESCAPES = /\x1b\[([0-9;]*)([A-Za-z])|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)?|\x1b[@-Z\\-_=>]/g;

  function initial() { return { fg: null, bg: null, bold: false, dim: false, italic: false, underline: false, inverse: false }; }
  function copy(state) { var out = {}; for (var key in state) out[key] = state[key]; return out; }
  function rgb(r, g, b) { return "rgb(" + (r || 0) + "," + (g || 0) + "," + (b || 0) + ")"; }
  function color256(n) {
    if (n < 16) return PALETTE[n];
    if (n < 232) { n -= 16; return rgb(STEPS[Math.floor(n / 36)], STEPS[Math.floor(n / 6) % 6], STEPS[n % 6]); }
    var v = 8 + (n - 232) * 10;
    return rgb(v, v, v);
  }
  // 38/48 extended colours: ;5;n (256) or ;2;r;g;b (truecolour). Returns
  // [css colour or null, codes used].
  function extended(codes, i) {
    if (codes[i + 1] === 5 && codes[i + 2] >= 0 && codes[i + 2] < 256) return [color256(codes[i + 2]), 2];
    if (codes[i + 1] === 2) return [rgb(codes[i + 2], codes[i + 3], codes[i + 4]), 4];
    return [null, 1];
  }
  function sgr(state, text) {
    var codes = text === "" ? [0] : text.split(";").map(function (part) { return part === "" ? 0 : Number(part); });
    for (var i = 0; i < codes.length; i++) {
      var c = codes[i];
      if (c === 0) state = initial();
      else if (c === 1) state.bold = true;
      else if (c === 2) state.dim = true;
      else if (c === 3) state.italic = true;
      else if (c === 4) state.underline = true;
      else if (c === 7) state.inverse = true;
      else if (c === 22) { state.bold = false; state.dim = false; }
      else if (c === 23) state.italic = false;
      else if (c === 24) state.underline = false;
      else if (c === 27) state.inverse = false;
      else if (c >= 30 && c <= 37) state.fg = c - 30;
      else if (c === 39) state.fg = null;
      else if (c >= 40 && c <= 47) state.bg = c - 40;
      else if (c === 49) state.bg = null;
      else if (c >= 90 && c <= 97) state.fg = c - 90 + 8;
      else if (c >= 100 && c <= 107) state.bg = c - 100 + 8;
      else if (c === 38 || c === 48) {
        var found = extended(codes, i);
        if (found[0]) state[c === 38 ? "fg" : "bg"] = found[0];
        i += found[1];
      }
    }
    return state;
  }
  function paint(value, bright) {
    if (typeof value === "number") return PALETTE[bright && value < 8 ? value + 8 : value];
    return value;
  }
  function style(state) {
    var out = {};
    var fg = paint(state.fg, state.bold), bg = paint(state.bg, false);
    if (state.inverse) { var swap = fg || FOREGROUND; fg = bg || BACKGROUND; bg = swap; }
    if (fg) out.color = fg;
    if (bg) out.backgroundColor = bg;
    // The game sends almost every colour bold (&W is 1;37): bold is the bright colour, as in
    // xterm, so a whole log is not heavy. Bold stays only where no basic colour shows it.
    if (state.bold && !(typeof state.fg === "number" && state.fg < 8)) out.fontWeight = "bold";
    if (state.dim) out.opacity = "0.7";
    if (state.italic) out.fontStyle = "italic";
    if (state.underline) out.textDecoration = "underline";
    return out;
  }
  // parse(text, state) -> { segments: [{ text, style }], state }. The state
  // carries over to the next line, as in a terminal.
  function parse(text, state) {
    state = copy(state);
    var segments = [], last = 0, match;
    function push(end) { if (end > last) segments.push({ text: text.slice(last, end), style: style(state) }); }
    ESCAPES.lastIndex = 0;
    while ((match = ESCAPES.exec(text))) {
      push(match.index);
      last = ESCAPES.lastIndex;
      if (match[2] === "m") state = sgr(state, match[1]);
    }
    push(text.length);
    return { segments: segments, state: state };
  }

  var out = document.getElementById("lotj-term-out");
  var byId = {}, ansi = initial();
  var history = [], cursor = 0, draft = "", secret = false;
  // I18N-04: translating is on when Lua says so ("term.tr"); a state is told once.
  var translating = false, told = {}, LETTERS = /[A-Za-z]{2}/;
  // onAppend(row, line): the deck decorates each new row (RP LOG time, chat tag).
  var api = { parse: parse, initial: initial, LIMIT: LIMIT, onSecret: null, onAppend: null, onOutcome: null };
  var OUTCOMES = { ok: 1, incomplete: 1, fail: 1 };

  // DECK-29: an echo's outcome colours its row; the hover is the game's answer.
  function settle(row, line) {
    if (!OUTCOMES[line.outcome]) return;
    Object.keys(OUTCOMES).forEach(function (name) { row.classList.remove("out-" + name); });
    row.classList.add("out-" + line.outcome);
    var answer = typeof line.answer === "string" ? line.answer : "";
    row.setAttribute("data-answer", answer);
    if (answer) row.setAttribute("title", answer);
    if (typeof api.onOutcome === "function") api.onOutcome(row, line);
  }

  // A Lua list may arrive as {"1":..}, {} or with null holes (MudForge 2.0.6762).
  function list(value) {
    if (!value || typeof value !== "object") return [];
    var items = Array.isArray(value) ? value
      : Object.keys(value).map(Number).sort(function (a, b) { return a - b; }).map(function (key) { return value[key]; });
    return items.filter(function (item) { return item !== null && item !== undefined; });
  }
  function atBottom() { return out.scrollTop + out.clientHeight >= out.scrollHeight - 4; }
  // Live 2026-12-08: the canopy opening over the RP LOG shrank it and left it at an old line.
  // A log at its end stays there when its box changes size; one the player scrolled up stays put.
  var stuck = true;
  out.addEventListener("scroll", function () { stuck = atBottom(); });
  if (typeof ResizeObserver === "function") {
    new ResizeObserver(function () { if (stuck) out.scrollTop = out.scrollHeight; }).observe(out);
  }
  function fill(row, line) {
    var parsed = parse(line.kind === "echo" ? "> " + line.text : String(line.text), line.kind === "note" ? initial() : ansi);
    if (!line.kind) ansi = parsed.state;
    parsed.segments.forEach(function (segment) {
      var span = document.createElement("span");
      span.textContent = segment.text;
      for (var key in segment.style) span.style[key] = segment.style[key];
      row.appendChild(span);
    });
    return parsed.segments.map(function (segment) { return segment.text; }).join("");
  }
  // A row of a fixed-column game table (PRACTICE, SLIST): runs of 3+ spaces
  // between words, a deep indent before a word, or a long rule of dashes.
  var TABLE = /\S {3,}\S|^ {4,}\S|-{12,}/;
  function append(line, index) {
    var row = document.createElement("div");
    row.className = line.kind === "echo" || line.kind === "note" ? "line " + line.kind : "line";
    row.setAttribute("data-id", line.id);
    var plain = fill(row, line);
    if (!line.kind && TABLE.test(plain)) row.classList.add("pre");
    out.appendChild(row);
    byId[line.id] = row;
    if (typeof api.onAppend === "function") api.onAppend(row, line, index || 0);
    if (line.kind === "echo") settle(row, line);
    if (translating && !line.kind && !row.classList.contains("pre") && LETTERS.test(plain)) incoming(row, plain);
    while (out.children.length > LIMIT) {
      var oldest = out.children[0];
      delete byId[oldest.getAttribute("data-id")];
      oldest.remove();
    }
  }
  function tell(state) {
    if (told[state]) return;
    told[state] = true;
    mudforge.send("term.trState", { state: state });
  }
  // incoming(row, plain): the row shows the Portuguese; hover or click: the original.
  function incoming(row, plain) {
    LotjTranslate.translate(plain, "en", "pt").then(function (text) {
      if (text === plain || !row.parentNode) return;
      var span = document.createElement("span");
      span.className = "tr-text";
      span.textContent = text;
      row.appendChild(span);
      row.classList.add("tr");
      row.setAttribute("title", plain);
      row.addEventListener("click", function () {
        if (row.classList.contains("orig")) row.classList.remove("orig"); else row.classList.add("orig");
      });
    }, function (error) { if (error.kind !== "dropped") tell(error.kind); });
  }
  // A click or key press may download a language pack the translator needs.
  function gesture() { if (translating && told.download) { told.download = false; LotjTranslate.prepare(); } }
  document.addEventListener("pointerdown", gesture);
  document.addEventListener("keydown", gesture);
  function show(lines, pin) {
    var stick = pin || atBottom();
    lines.forEach(append);
    if (stick) { out.scrollTop = out.scrollHeight; stuck = true; }
  }
  function retract(ids) {
    ids.forEach(function (id) {
      var row = byId[id];
      if (!row) return;
      delete byId[id];
      row.remove();
    });
  }
  function setSecret(on) {
    secret = on === true;
    if (typeof api.onSecret === "function") api.onSecret(secret);
  }

  // submit(text): the deck's command slot pressed Enter. A password typed
  // after a password prompt is never kept.
  api.submit = function (text) {
    text = typeof text === "string" ? text : "";
    if (!secret && text !== "" && text !== history[history.length - 1]) {
      history.push(text);
      if (history.length > HISTORY) history.shift();
    }
    cursor = history.length;
    draft = "";
    mudforge.send("term.command", { text: text });
  };
  // history("up"|"down", current): the text the command slot should show.
  api.history = function (direction, current) {
    if (direction === "up") {
      if (cursor === 0) return current;
      if (cursor === history.length) draft = current;
      cursor -= 1;
      return history[cursor];
    }
    if (cursor >= history.length) return current;
    cursor += 1;
    return cursor === history.length ? draft : history[cursor];
  };
  api.isSecret = function () { return secret; };
  // row(id): the row of game line id, or null when it is gone or not shown yet.
  api.row = function (id) { return byId[id] || null; };
  // receive(message): a page message the deck forwards; true when it was ours.
  // synced: a scrollback (term.reset) arrived. New lines before one mean the
  // page loaded after Lua posted it (a shown widget reloads): ask once more.
  var synced = false, asked = false;
  api.receive = function (message) {
    if (!message) return false;
    if (message.event === "term.lines") {
      if (!synced && !asked) { asked = true; mudforge.send("term.ready", {}); }
      show(list(message.lines), false);
    }
    else if (message.event === "term.retract") retract(list(message.ids));
    else if (message.event === "term.outcome") { if (byId[message.id]) settle(byId[message.id], message); }
    else if (message.event === "term.echo") {
      // DECK-28: silent key commands merged into this echo's line.
      var row = byId[message.id];
      if (row) { row.textContent = ""; fill(row, { kind: "echo", text: String(message.text) }); }
    }
    else if (message.event === "term.reset") {
      synced = true;
      out.textContent = "";
      byId = {};
      ansi = initial();
      setSecret(message.secret);
      show(list(message.lines), true);
    } else if (message.event === "term.secret") setSecret(message.on);
    else if (message.event === "term.tr") {
      translating = message.on === true;
      LotjTranslate.phrases(message.phrases);
      var terms = message.terms || {};
      LotjTranslate.terms(terms.keep, terms.pt, terms.chat);
      LotjTranslate.onState = tell;
      LotjTranslate.offline(translating && message.bergamot === true);
      if (translating && LotjTranslate.engine() === "none") tell("unavailable");
    } else if (message.event === "term.translate") {
      var id = message.id;
      LotjTranslate.outgoing(message.command, String(message.text)).then(function (text) {
        mudforge.send("term.translated", { id: id, text: text });
      }, function (error) {
        if (error.kind === "download") told.download = true;
        mudforge.send("term.translated", { id: id, error: error.kind });
      });
    }
    else return false;
    return true;
  };
  mudforge.send("term.ready", {});
  return api;
})();
</script>]==]

-- create(ports): ports.newApp(publish) → the terminal use case; I18N-04,
-- optional: ports.translated(data) gets a "term.translated" answer and
-- ports.trState(state) a translator state ("unavailable", "download", "failed").
-- Returns { css, markup, script, app, attach(post), handle(event, data),
--   translating(on, phrases, terms, bergamot), ask(id, text) -> true when a page took it }.
local function create(ports)
  local post
  local setup = { event = "term.tr", on = false }
  local app = ports.newApp(function(message)
    message.event = "term." .. message.event
    if post then post(message) end
  end)
  return {
    css = CSS, markup = MARKUP, script = SCRIPT, app = app,
    -- attach(post): the deck's window post; a later "term.ready" sends the scrollback.
    attach = function(fn) post = fn end,
    -- I18N-04: game lines shown in Portuguese (phrases: the fixed lines, en -> pt).
    -- bergamot: the player's offline translator switch (lotj-set offline_translator).
    translating = function(on, phrases, terms, bergamot)
      setup = { event = "term.tr", on = on == true, phrases = phrases, terms = terms, bergamot = bergamot == true }
      if post then post(setup) end
    end,
    ask = function(id, text, command)
      return post ~= nil and post({ event = "term.translate", id = id, text = text, command = command }) == true
    end,
    -- handle(event, data): a page message; true when it was the terminal's.
    handle = function(event, data)
      if event == "term.ready" then
        app.ready()
        if post then post(setup) end
      elseif event == "term.translated" then
        if ports.translated then ports.translated(data) end
      elseif event == "term.trState" then
        if ports.trState and type(data) == "table" then ports.trState(data.state) end
      elseif event == "term.command" then
        app.submit(type(data) == "table" and data.text or nil)
      else
        return false
      end
      return true
    end,
  }
end

return { create = create }
