-- lotj-ui-kit.lua
-- Shared console kit (UI-02): every LotJ panel is a frameless MudForge HTML
-- widget that draws its own hardware (docs/ui/README.md "Console key and
-- depth"). The kit owns the theme tokens, the casing / bezel / CRT / Console
-- Key CSS, the embedded Aurebesh AF font, the drag grip, and the [_] dock and
-- OFF buttons. Feature widgets only supply their body markup and script.

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local createWidget = host.createWidget or createWidget
local registerWidgetEvent = host.registerWidgetEvent or registerWidgetEvent
local sendWidgetMessage = host.sendWidgetMessage or sendWidgetMessage
local getWidgetProperty = host.getWidgetProperty or getWidgetProperty

-- Theme tokens. Neutral is the default console (the datapad design);
-- Empire is the approved clan console (gunmetal hull, red vector screens).
local THEMES = {
  neutral = {
    ["hull-1"] = "#8d8778", ["hull-2"] = "#6f6a5e", ["hull-3"] = "#57534a", ["hull-ink"] = "#2a2822",
    bezel = "#2b2a27", ["scr-1"] = "#1d2a14", ["scr-2"] = "#0d140a", ["scr-3"] = "#070a05",
    ph = "#a8e86a", ["ph-hi"] = "#d8ffa8", ["ph-dim"] = "#6f9a4a", ["ph-edge"] = "#3f5a2a",
    ["ph-glow"] = "rgba(168,232,106,.45)", ["soft-1"] = "#8ff06a", ["soft-2"] = "#3fae3a",
  },
  empire = {
    ["hull-1"] = "#6b7178", ["hull-2"] = "#4b5057", ["hull-3"] = "#33373d", ["hull-ink"] = "#e3e6ea",
    bezel = "#c9ccd1", ["scr-1"] = "#241010", ["scr-2"] = "#140808", ["scr-3"] = "#070303",
    ph = "#ff5a45", ["ph-hi"] = "#ffc2b8", ["ph-dim"] = "#a3392d", ["ph-edge"] = "#5a1f19",
    ["ph-glow"] = "rgba(255,90,69,.45)", ["soft-1"] = "#ff7a66", ["soft-2"] = "#c8281a",
  },
}

local TITLE_BAR = 30

-- Strings (I18N-01): the root hands the kit a language port, language(port)
-- with lang() -> "en" | "pt-BR", strings() -> the flat locale table,
-- t(key, vars, default) -> text (src/domain/i18n.lua) and
-- detected(navigatorLanguage). Widgets translate their Lua-side text (window
-- titles, dock labels, command descriptions) with kit.t. Each page gets the
-- strings at build time and again on relabel(); with no port, en and none.
local i18n = nil
local iconSet = nil -- icons(set): src/adapters/ui/lotj-icons.lua, for pages built with icons = true
local targets = {} -- widget ids relabel() reaches: every kit window, plus follow(id)
local lookState = {} -- UI-14 / UI-13: { clean, read }, set by look(); new pages start in it

local function themeVars(name)
  return THEMES[name] or THEMES.neutral
end

local function cssVars(vars)
  local keys = {}
  for key in pairs(vars) do keys[#keys + 1] = key end
  table.sort(keys)
  local parts = {}
  for _, key in ipairs(keys) do parts[#parts + 1] = "--" .. key .. ":" .. vars[key] .. ";" end
  return ":root{" .. table.concat(parts) .. "}"
end

local CSS = [==[
*{box-sizing:border-box}
html,body{margin:0;height:100%;overflow:hidden;background:transparent;color:var(--ph);
  font:11px "Share Tech Mono",Consolas,"Courier New",monospace}
button,input{font:inherit;color:inherit}
[hidden]{display:none!important}
.grow{flex:1}
.case{position:absolute;inset:6px;display:flex;flex-direction:column;gap:8px;padding:8px 14px 10px;border-radius:22px;
  background:linear-gradient(180deg,var(--hull-1) 0%,var(--hull-2) 55%,var(--hull-3) 100%);
  box-shadow:0 10px 24px rgba(0,0,0,.6),inset 0 2px 0 rgba(255,255,255,.35),inset 0 -3px 0 rgba(0,0,0,.35)}
.head{display:flex;align-items:center;gap:10px;min-height:20px;color:var(--hull-ink);letter-spacing:2px;font-size:12px;
  user-select:none}
[data-grip]{touch-action:none}
.head .grip-lines{flex:1;height:6px;opacity:.5;
  background:repeating-linear-gradient(90deg,var(--hull-ink) 0 1px,transparent 1px 4px)}
.bezel{flex:1;min-height:0;display:flex;border-radius:14px;padding:8px;background:var(--bezel);
  box-shadow:inset 0 3px 8px rgba(0,0,0,.8),0 1px 0 rgba(255,255,255,.25)}
.crt{position:relative;flex:1;min-height:0;display:flex;flex-direction:column;border-radius:9px;overflow:hidden;
  background:radial-gradient(ellipse at 50% 40%,var(--scr-1) 0%,var(--scr-2) 70%,var(--scr-3) 100%);
  text-shadow:0 0 4px var(--ph-glow)}
.crt::after{content:"";position:absolute;inset:0;pointer-events:none;
  background:repeating-linear-gradient(0deg,rgba(0,0,0,.25) 0 1px,transparent 1px 3px),
    linear-gradient(160deg,rgba(255,255,255,.07),transparent 40%)}
.screen{flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:6px;padding:6px 9px}
.tabs{display:flex;gap:2px;flex-wrap:wrap;align-items:center;border-bottom:1px solid var(--ph-edge);padding-bottom:4px}
.tab{border:0;background:none;padding:2px 8px;cursor:pointer;color:var(--ph-dim)}
.tab[aria-selected="true"]{background:var(--ph);color:var(--scr-3);text-shadow:none;box-shadow:0 0 8px var(--ph-glow)}
.field{background:rgba(0,0,0,.45);border:1px solid var(--ph-edge);color:var(--ph-hi);padding:2px 5px;min-width:0}
.field:focus{outline:none;border-color:var(--ph);box-shadow:0 0 6px var(--ph-glow)}
.field.invalid{border-color:#ff3b30}
.dim{color:var(--ph-dim)}
.note{font-size:9px;color:var(--ph-dim)}
.soft{border:1px solid var(--ph-edge);border-radius:3px;padding:3px 9px;cursor:pointer;color:var(--scr-3);text-shadow:none;
  max-width:100%;min-width:0;white-space:normal;overflow-wrap:anywhere;line-height:1.25;text-align:center;
  background:linear-gradient(180deg,var(--soft-1),var(--soft-2));
  box-shadow:0 0 6px var(--ph-glow),inset 0 1px 0 rgba(255,255,255,.45),0 2px 0 rgba(0,0,0,.6)}
.soft:active{transform:translateY(1px);box-shadow:0 0 3px var(--ph-glow)}
.soft.danger{--soft-1:#ff6a5e;--soft-2:#c8221a;box-shadow:0 0 6px rgba(255,59,48,.5),inset 0 1px 0 rgba(255,255,255,.45)}
.soft.armed{outline:1px dashed #fff;animation:lotj-blink .6s steps(2) infinite}
.keys{display:flex;gap:12px;justify-content:center;flex-wrap:wrap;align-items:flex-end}
.key{border:0;background:none;padding:0;width:46px;cursor:pointer;display:flex;flex-direction:column;align-items:center;gap:3px}
.key .lbl{font-size:10px;line-height:12px;height:12px;color:var(--hull-ink);white-space:nowrap}
.well{display:block;width:40px;height:34px;padding:3px;border-radius:5px;background:#1c1b18;
  box-shadow:inset 0 2px 3px #000,0 1px 0 rgba(255,255,255,.25)}
.cap{display:block;height:100%;border-radius:3px;
  background:linear-gradient(180deg,rgba(255,255,255,.55) 0%,var(--c) 30%,var(--c) 70%,rgba(0,0,0,.35) 100%);
  box-shadow:0 0 12px var(--c),0 2px 0 #000}
.key:active .cap{transform:translateY(2px);box-shadow:0 0 4px var(--c)}
.key:focus-visible,.soft:focus-visible,.tab:focus-visible{outline:1px dashed var(--ph-hi);outline-offset:2px}
.amber{--c:#ff9a1f}.green{--c:#4dff7a}.red{--c:#ff3b30}.blue{--c:#3d8bff}.white{--c:#e8edf2}
.soft,.key .lbl{text-align:center;white-space:nowrap}
.script .key .lbl,.script .soft{font-family:"LotjAurebesh","Share Tech Mono",monospace}
/* The translation (hover, focus, or the .basic measuring pass) is drawn bold
   so its weight matches the heavy Aurebesh strokes; the width stays fixed. */
.script .key:hover .lbl,.script .key:focus-visible .lbl,.script .soft:hover,.script .soft:focus-visible,
.script .basic,.script .key .lbl.basic{
  font-family:"Share Tech Mono",Consolas,"Courier New",monospace;font-weight:700;
  -webkit-text-stroke:.35px currentColor;letter-spacing:.3px}
/* UI-17 · A touch screen (any width) has no hover to translate Aurebesh nor a pointer
   to aim at a small cap: keys read in Basic and are 44 px tall. */
@media (hover:none),(pointer:coarse){
  .key,.soft{min-height:44px}
  .script .key .lbl,.script .soft{font-family:"Share Tech Mono",Consolas,"Courier New",monospace;font-weight:700;
    -webkit-text-stroke:.35px currentColor;letter-spacing:.3px}
}
@keyframes lotj-blink{50%{opacity:.45}}
/* A floating pad's ✕ (QA-05, live 2026-12-03: the Datapad and Holocron had no
   visible way out). It sits in the head row, left of MudForge's own settings gear
   (24x24 at right-56, top+4, invisible until hover, which took its clicks), far
   from the case's corner. Its hit area is 44px wide and stays in the head row
   (0-40px), off the row below. Overlay level 20. */
.pad .head{padding-right:80px}
#lotj-close{position:absolute;top:10px;right:68px;z-index:20;width:26px;height:24px;padding:0;cursor:pointer;
  border:1px solid var(--hull-ink);border-radius:4px;background:rgba(0,0,0,.25);color:var(--hull-ink);
  font-size:12px;line-height:22px;text-align:center}
#lotj-close::before{content:"";position:absolute;inset:-10px -9px -6px -9px}
#lotj-close:hover{color:#ff3b30;border-color:#ff3b30}
#lotj-close:focus-visible{outline:1px dashed var(--ph-hi);outline-offset:2px}
@media (prefers-reduced-motion:reduce){.soft.armed{animation:none}}
/* List icons (UI-10, LotjIcon): game-icons.net shapes in the colour of their
   group (--kind-*, per deck theme in src/domain/deck-themes.lua; these
   fallbacks for a pad), lit like the phosphor around them. */
.ico{display:inline-flex;flex:none;width:1.3em;height:1.3em;vertical-align:-.25em;color:var(--kind-misc,#8A7A50);
  filter:drop-shadow(0 0 2px currentColor)}
.ico svg{width:100%;height:100%;display:block}
.ico.kind-arms{color:var(--kind-arms,#FF5E4D)}.ico.kind-wear{color:var(--kind-wear,#7FB6E6)}
.ico.kind-supply{color:var(--kind-supply,#7BE08F)}.ico.kind-tech{color:var(--kind-tech,#5FD6E6)}
.ico.kind-value{color:var(--kind-value,#F7C948)}
/* UI-14 · clean mode (setting clean_mode, kit.look): no decoration, the
   theme's colours kept. No wear or grain painting (the painters read these
   amounts), no glows or shadows, no scanlines or hull pinstripes. */
html[data-clean] *{--wear-amount:0!important;--grain-amount:0!important;text-shadow:none!important;
  box-shadow:none!important;filter:none!important}
html[data-clean] .crt::after{content:none}
html[data-clean] .grip-lines{background:none}
html[data-read] .os-scrollbar-handle,
html[data-clean] .os-scrollbar-handle{background-image:none!important}
/* UI-13 · reading aid (setting reading_aid; dyslexia and ADHD, after the BDA
   style guide and WCAG 2.2 1.4.12 text spacing): Atkinson Hyperlegible (SIL
   OFL 1.1, loaded by LotjLook only while the aid is on), wider letter, word
   and line spacing, no italics or CSS capitals, nothing that moves or
   flickers, no decoration, and a clear ring on the control in use. */
html[data-read] body,html[data-read] body *{font-family:"Atkinson Hyperlegible",Verdana,Tahoma,sans-serif!important;
  letter-spacing:.06em;word-spacing:.16em;font-style:normal!important;text-transform:none!important}
html[data-read] body{line-height:1.5}
html[data-read] p,html[data-read] .text,html[data-read] .readout{line-height:1.5}
html[data-read] *,html[data-read] *::before,html[data-read] *::after{animation:none!important;transition:none!important;
  --wear-amount:0!important;--grain-amount:0!important;text-shadow:none!important}
html[data-read] .crt::after{content:none}
html[data-read] .grip-lines{background:none}
html[data-read] :focus-visible{outline-width:3px!important;outline-style:solid!important;outline-offset:2px}
]==]

local SCROLL_CSS = [==[
/* Our own scrollbars (LotjScroll below). The host carries the box's classes,
   so its place, size, padding and frame; the box inside it (the viewport)
   drops its own frame so nothing is drawn twice. The bar is a recessed slot
   with a ribbed, lit handle in the console's colours (--lotj-sb, --lotj-sb-hi;
   default: the pad's phosphor). */
.lotj-scroll[hidden]{display:none!important}
.lotj-scroll:not([hidden]){display:flex!important}
/* The library sets the box's width, side margins and padding inline (from the
   host's padding): only the top margin is cleared here. */
.lotj-scroll-vp{position:relative!important;flex:auto!important;align-self:stretch!important;
  height:auto!important;min-width:0!important;max-width:none!important;min-height:0!important;max-height:none!important;
  margin-top:0!important;border:0!important;border-radius:0!important;background:none!important;box-shadow:none!important;
  animation:none!important;transform:none!important;isolation:auto!important;outline:none}
/* Lenis moves the box itself: the browser's own smoothing would fight it. */
.lotj-scroll-vp.lenis-smooth{scroll-behavior:auto!important}
.lotj-scroll-vp:not([data-overlayscrollbars-viewport~=arrange])::before,
.lotj-scroll-vp:not([data-overlayscrollbars-viewport~=noContent])::after{content:none!important}
/* .os-scrollbar.os-theme-lotj: above the library's own .os-scrollbar defaults, which load later. */
.os-scrollbar.os-theme-lotj{--os-size:8px;--os-padding-perpendicular:2px;--os-padding-axis:3px;
  --os-track-border-radius:2px;--os-handle-border-radius:2px;--os-track-bg:rgba(0,0,0,.4);
  --os-track-bg-hover:rgba(0,0,0,.55);--os-track-bg-active:rgba(0,0,0,.55);
  --os-handle-bg:var(--lotj-sb,var(--ph-dim));--os-handle-bg-hover:var(--lotj-sb-hi,var(--ph));
  --os-handle-bg-active:var(--lotj-sb-hi,var(--ph));--os-handle-min-size:24px;--os-handle-interactive-area-offset:4px}
.os-scrollbar.os-theme-lotj .os-scrollbar-track{box-shadow:inset 0 1px 2px #000}
.os-scrollbar.os-theme-lotj .os-scrollbar-handle{box-shadow:0 0 4px var(--lotj-sb-glow,var(--ph-glow));
  background-image:repeating-linear-gradient(0deg,transparent 0 3px,rgba(0,0,0,.35) 3px 4px)}
.os-scrollbar-horizontal.os-theme-lotj .os-scrollbar-handle{
  background-image:repeating-linear-gradient(90deg,transparent 0 3px,rgba(0,0,0,.35) 3px 4px)}
]==]

local SCRIPT = [==[<script>
// Lua tables reach the page as JSON objects: a list may arrive as {} (empty)
// or as {"1":..,"2":..}. LotjNorm turns those back into arrays, recursively;
// LotjOnMessage hands every message to the page already normalised (the
// client does not let a page replace mudforge.onMessage itself).
function LotjNorm(value) {
  // A hole in a Lua list arrives as null: lists keep only real entries.
  if (Array.isArray(value)) return value.filter(function (item) { return item !== null; }).map(LotjNorm);
  if (!value || typeof value !== "object") return value;
  var keys = Object.keys(value);
  if (!keys.length) return [];
  var list = keys.every(function (key, i) { return /^[1-9][0-9]*$/.test(key); });
  if (list) {
    var numbers = keys.map(Number).sort(function (a, b) { return a - b; });
    list = numbers.every(function (n, i) { return n === i + 1; });
    if (list) return numbers.map(function (n) { return value[String(n)]; }).filter(function (item) { return item !== null; }).map(LotjNorm);
  }
  var out = {};
  keys.forEach(function (key) { out[key] = LotjNorm(value[key]); });
  return out;
}
function LotjOnMessage(fn) {
  mudforge.onMessage(function (message) { return fn(LotjNorm(message)); });
}
// Strings from Lua (src/domain/locale-*.lua): page() defines LotjStrings and
// LotjLang, the kit's "i18n" message replaces them. t(key, vars) interpolates
// %{name} and picks one/other by vars.count (the rules of src/domain/i18n.lua);
// apply() fills [data-t] text and the aria-label, title, placeholder and tip of
// [data-t-aria], [data-t-title], [data-t-placeholder], [data-t-tip]. onChange(fn) runs after
// a language change, so a page re-renders what its script wrote.
// <LotjI18n>
var LotjI18n = (function () {
  var strings = typeof LotjStrings === "object" && LotjStrings ? LotjStrings : {};
  var lang = typeof LotjLang === "string" ? LotjLang : "en";
  var listeners = [];
  var ATTRS = [["data-t-aria", "aria-label"], ["data-t-title", "title"], ["data-t-placeholder", "placeholder"],
    ["data-t-tip", "data-tip"]];
  function form(count) {
    var n = Math.abs(Number(count) || 0);
    if (/^pt/.test(lang)) return n === 0 || n === 1 ? "one" : "other";
    return n === 1 ? "one" : "other";
  }
  function t(key, vars) {
    var value = strings[key];
    vars = vars || {};
    if (value === undefined || value === null) return key;
    if (typeof value === "object") value = value[form(vars.count)] || value.other;
    // As kikito's interpolate in Lua: a missing value reads "nil".
    return String(value).replace(/%\{\s*(\w+)\s*\}/g, function (all, name) {
      return name in vars ? String(vars[name]) : "nil";
    });
  }
  function apply() {
    document.querySelectorAll("[data-t]").forEach(function (el) { el.textContent = t(el.getAttribute("data-t")); });
    ATTRS.forEach(function (pair) {
      document.querySelectorAll("[" + pair[0] + "]").forEach(function (el) {
        el.setAttribute(pair[1], t(el.getAttribute(pair[0])));
      });
    });
  }
  function set(next, table) {
    if (typeof next === "string") lang = next;
    if (table && typeof table === "object") strings = table;
    document.documentElement.setAttribute("lang", lang);
    apply();
    listeners.forEach(function (fn) { fn(lang); });
  }
  return { t: t, apply: apply, set: set, lang: function () { return lang; },
    onChange: function (fn) { listeners.push(fn); } };
})();
// </LotjI18n>
// LotjLook (UI-14, UI-13): the page's look, on <html>: data-clean (clean
// mode) and data-read (reading aid, whose font loads the first time it is on).
// set(look) from the "look" message; onChange(fn) hears every change.
var LotjLook = (function () {
  var root = document.documentElement, look = {}, listeners = [], fontLoaded = false;
  var FONT = "https://fonts.googleapis.com/css2?family=Atkinson+Hyperlegible:wght@400;700&display=swap";
  function mark(name, on) { if (on) root.setAttribute(name, ""); else root.removeAttribute(name); }
  function set(next) {
    look = { clean: next.clean === true, read: next.read === true };
    mark("data-clean", look.clean);
    mark("data-read", look.read);
    if (look.read && !fontLoaded) {
      fontLoaded = true;
      var link = document.createElement("link");
      link.setAttribute("rel", "stylesheet");
      link.setAttribute("href", FONT);
      document.head.appendChild(link);
    }
    listeners.forEach(function (fn) { fn(look); });
  }
  return { set: set, get: function () { return look; }, onChange: function (fn) { listeners.push(fn); } };
})();
var LotjUi = (function () {
  var root = document.documentElement;
  // Keys keep one width whether the label shows Aurebesh or the translation:
  // the wider of the two renderings is fixed on the element (and redone when
  // its text changes).
  function lock(el) {
    var text = el.textContent;
    if (el.getAttribute("data-w") === text) return;
    el.style.width = "";
    var script = el.offsetWidth || 0;
    el.classList.add("basic");
    var basic = el.offsetWidth || 0;
    el.classList.remove("basic");
    if (!script && !basic) return;
    el.style.width = Math.max(script, basic) + "px";
    el.setAttribute("data-w", text);
  }
  function lockAll() {
    document.querySelectorAll(".soft,.lbl").forEach(lock);
  }
  function send(event, data) { mudforge.send(event, data || {}); }
  function applyTheme(vars) {
    for (var key in vars) root.style.setProperty("--" + key, vars[key]);
  }
  function setScript(on) {
    if (on === false) document.body.classList.remove("script");
    else document.body.classList.add("script");
    document.querySelectorAll("[data-w]").forEach(function (el) { el.setAttribute("data-w", ""); });
    lockAll();
  }
  // Drag grip: screen coordinates stay put while the widget moves under the
  // pointer, so deltas are summed per animation frame and Lua calls moveWidget.
  function grip(el) {
    var last = null, dx = 0, dy = 0, queued = false;
    function flush() {
      queued = false;
      if (dx || dy) { send("grip", { dx: dx, dy: dy }); dx = 0; dy = 0; }
    }
    el.addEventListener("pointerdown", function (event) {
      if (event.target.closest && event.target.closest("button,input")) return;
      last = { x: event.screenX, y: event.screenY };
      if (el.setPointerCapture) el.setPointerCapture(event.pointerId);
      event.preventDefault();
    });
    el.addEventListener("pointermove", function (event) {
      if (!last) return;
      dx += event.screenX - last.x; dy += event.screenY - last.y;
      last = { x: event.screenX, y: event.screenY };
      if (!queued) { queued = true; requestAnimationFrame(flush); }
    });
    function end() { last = null; }
    el.addEventListener("pointerup", end);
    el.addEventListener("pointercancel", end);
  }
  function bindWindow() {
    LotjI18n.apply();
    // The client's locale picks the language while the setting is auto.
    if (typeof navigator !== "undefined" && navigator.language) send("locale", { lang: navigator.language });
    lockAll();
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(lockAll);
    if (typeof MutationObserver === "function") {
      var queued = false;
      new MutationObserver(function () {
        if (queued) return;
        queued = true;
        requestAnimationFrame(function () { queued = false; lockAll(); });
      }).observe(document.body, { childList: true, subtree: true, characterData: true });
    }
    // Windows move with MudForge's native title bar (smooth); the casing head
    // is a label. grip() stays for a window created without a title bar.
    document.querySelectorAll("[data-window]").forEach(function (el) {
      el.addEventListener("click", function () { send("window", { action: el.getAttribute("data-window") }); });
    });
  }
  // Messages the kit owns; returns true when it handled one.
  function handle(message) {
    if (!message) return false;
    if (message.event === "theme") { applyTheme(message.vars || {}); return true; }
    if (message.event === "script") { setScript(message.on); return true; }
    if (message.event === "i18n") { LotjI18n.set(message.lang, message.strings); return true; }
    if (message.event === "look") { LotjLook.set(message); return true; }
    return false;
  }
  return { send: send, applyTheme: applyTheme, setScript: setScript, grip: grip, bindWindow: bindWindow, handle: handle,
    lockAll: lockAll };
})();
// <LotjFull>
// Full text on hover (UI-07): a box a rule cuts with an ellipsis (text-overflow
// or line-clamp) gets its whole text as its tip (data-tip, drawn by LotjTip)
// while it is cut, on hover and on keyboard focus, in every kit page and every
// page localize() builds. The nearest cut box within four levels of the
// pointer wins; a box with its own tip or title keeps it.
var LotjFull = (function () {
  function clipped(el) {
    var style = getComputedStyle(el);
    var cuts = style.textOverflow === "ellipsis" || (!!style.webkitLineClamp && style.webkitLineClamp !== "none");
    return cuts && (el.scrollWidth > el.clientWidth + 1 || el.scrollHeight > el.clientHeight + 1);
  }
  function show(event) {
    for (var el = event.target, depth = 0; el && el.getAttribute && depth < 4; el = el.parentNode, depth++) {
      var ours = el.getAttribute("data-full-title") !== null;
      if (!ours && (el.getAttribute("title") || el.getAttribute("data-tip"))) return;
      if (clipped(el)) {
        el.setAttribute("data-tip", (el.textContent || "").replace(/\s+/g, " ").trim());
        el.setAttribute("data-full-title", "");
        return;
      }
      if (ours) { el.removeAttribute("data-tip"); el.removeAttribute("data-full-title"); }
    }
  }
  document.addEventListener("mouseover", show);
  document.addEventListener("focusin", show);
  // UI-17: a touch screen has no hover: a press marks the cut box before LotjTip reads it.
  document.addEventListener("pointerdown", function (event) {
    if (event.pointerType === "touch" || event.pointerType === "pen") show(event);
  });
  return { show: show };
})();
// </LotjFull>
// <LotjTip>
// Hover tips (UI-11): one tooltip per page for every element with a tip:
// data-tip="text", data-t-tip="locale.key" (LotjI18n fills data-tip) or a
// plain title (moved to data-tip on hover, so the browser's own grey tip never
// shows). It opens after a short pause on hover and at once on keyboard
// focus, below the element (above it when there is no room below), never over
// it, clamped inside the window; pointer-events:none, so it never takes a
// click. Escape, a press, leaving or blurring the element closes it.
// UI-17 · Touch (no hover; iOS does not focus a tapped button): a tap on text
// opens its tip, a second tap or a tap outside closes it; on a control the tap
// stays the control's and a long press (HOLD) shows the tip, swallowing the
// click its lift makes. A finger that moves is a scroll or a drag. Its CSS
// comes with it (pages localize() builds have no kit CSS); colours fall back
// to the neutral console when a page has no theme tokens. Level 29 (popovers).
var LotjTip = (function () {
  var DELAY = 350, GAP = 6, EDGE = 4, HOLD = 500, SLOP = 10;
  var CONTROL = 'button,a,input,select,textarea,label,[role="button"],[tabindex]';
  var CSS = "#lotj-tip{position:fixed;z-index:29;left:0;top:0;max-width:min(280px,calc(100vw - 8px));padding:4px 8px 5px;"
    + "pointer-events:none;font:10px/1.35 \"Share Tech Mono\",Consolas,\"Courier New\",monospace;letter-spacing:.3px;"
    + "white-space:pre-line;overflow-wrap:anywhere;color:var(--ph-hi,#d8ffa8);text-shadow:0 0 4px var(--ph-glow,rgba(168,232,106,.45));"
    + "background:repeating-linear-gradient(0deg,rgba(255,255,255,.035) 0 1px,transparent 1px 3px),rgba(4,7,3,.95);"
    + "border:1px solid var(--ph-edge,#3f5a2a);border-left:3px solid var(--ph,#a8e86a);border-radius:3px;"
    + "box-shadow:0 0 8px var(--ph-glow,rgba(168,232,106,.45)),0 4px 12px rgba(0,0,0,.7)}"
    + "#lotj-tip[hidden]{display:none}";
  var box = null, timer = null, current = null;
  // touched: the last pointer was a finger (its emulated mouseover and focus are
  // not hover); press: the finger down now; swallow: the click after a long press.
  var touched = false, press = null, swallow = false;
  // find(el): the nearest element with a tip (a title becomes its data-tip).
  function find(el) {
    for (; el && el.getAttribute; el = el.parentNode) {
      var title = el.getAttribute("title");
      if (title) { el.setAttribute("data-tip", title); el.removeAttribute("title"); }
      if (el.getAttribute("data-tip")) return el;
    }
    return null;
  }
  function make() {
    var style = document.createElement("style");
    style.textContent = CSS;
    document.head.appendChild(style);
    box = document.createElement("div");
    box.setAttribute("id", "lotj-tip");
    box.setAttribute("role", "tooltip");
    box.hidden = true;
    document.body.appendChild(box);
  }
  // floor(el): the bottom of the nearest scrolling box around el (the RP LOG
  // sits over the CMD bar), else the window's.
  function floor(el) {
    for (var node = el.parentNode; node && node.getBoundingClientRect; node = node.parentNode) {
      if (/auto|scroll/.test(getComputedStyle(node).overflowY || "")) return Math.min(innerHeight, node.getBoundingClientRect().bottom);
    }
    return innerHeight;
  }
  // place(el): below the element, else above it; inside the window sideways.
  function place(el) {
    var r = el.getBoundingClientRect(), w = box.offsetWidth || 0, h = box.offsetHeight || 0;
    var top = r.bottom + GAP;
    if (top + h > floor(el) - EDGE && r.top - GAP - h >= EDGE) top = r.top - GAP - h;
    var left = Math.max(EDGE, Math.min(r.left + r.width / 2 - w / 2, innerWidth - w - EDGE));
    box.style.left = Math.round(left) + "px";
    box.style.top = Math.round(top) + "px";
  }
  function show(el) {
    if (!box) make();
    current = el;
    box.textContent = el.getAttribute("data-tip");
    box.hidden = false;
    el.setAttribute("aria-describedby", "lotj-tip");
    place(el);
  }
  function hide() {
    if (timer) clearTimeout(timer);
    timer = null;
    if (current) current.removeAttribute("aria-describedby");
    current = null;
    if (box) box.hidden = true;
  }
  document.addEventListener("mouseover", function (event) {
    if (touched) return;
    var el = find(event.target);
    if (el && el === current) return;
    hide();
    if (el) timer = setTimeout(function () { show(el); }, DELAY);
  });
  document.addEventListener("focusin", function (event) {
    if (touched) return;
    var el = find(event.target);
    hide();
    if (el) show(el);
  });
  document.addEventListener("focusout", function () { if (!touched) hide(); });
  function finger(event) { return event.pointerType === "touch" || event.pointerType === "pen"; }
  document.addEventListener("pointerdown", function (event) {
    var open = current;
    touched = finger(event);
    swallow = false;
    hide();
    press = null;
    if (!touched) return;
    var t = event.target, el = find(t);
    if (!el) return;
    var control = !!(t.closest && t.closest(CONTROL));
    press = { el: el, x: event.clientX, y: event.clientY, control: control, open: el === open };
    // A key with its own menu (LotjMenu) keeps its long press for the menu.
    if (control && !(t.closest && t.closest("[data-menu]"))) {
      timer = setTimeout(function () { timer = null; press = null; swallow = true; show(el); }, HOLD);
    }
  });
  document.addEventListener("pointermove", function (event) {
    if (!finger(event)) { touched = false; return; }
    if (!press || Math.abs(event.clientX - press.x) + Math.abs(event.clientY - press.y) <= SLOP) return;
    press = null;
    hide();
  });
  document.addEventListener("pointerup", function () {
    var p = press;
    press = null;
    if (timer && !current) { clearTimeout(timer); timer = null; }
    if (p && !p.control && !p.open) show(p.el);
  });
  document.addEventListener("pointercancel", function () { press = null; if (!current) hide(); });
  document.addEventListener("click", function (event) {
    if (!swallow) return;
    swallow = false;
    event.preventDefault();
    event.stopPropagation();
  }, true);
  document.addEventListener("keydown", function (event) { touched = false; if (event.key === "Escape") hide(); });
  return { show: show, hide: hide };
})();
// </LotjTip>
// <LotjMenu>
// UI-09: LotjMenu.on(node, items): one menu on a right click, a long press (500 ms;
// a move or a lift cancels it) and the ContextMenu key or Shift+F10. items(at)
// builds the mudforge.showMenu list when it opens (at.target: what was pressed;
// an empty list opens nothing); the keyboard opens it under the node. UI-17: the
// deck and every page localize() builds share it (the Navigation pad's sectors),
// and data-menu keeps LotjTip's long press off the node.
var LotjMenu = (function () {
  function showAt(node, items, at) {
    var list = items(at);
    if (!list || !list.length) return false;
    if (at && at.clientX) return mudforge.showMenu(list, at);
    var r = node.getBoundingClientRect();
    return mudforge.showMenu(list, r.left + 8, r.bottom);
  }
  function on(node, items) {
    var timer = null, pressedAt = 0;
    function cancel() { clearTimeout(timer); timer = null; }
    node.setAttribute("data-menu", "");
    node.addEventListener("contextmenu", function (event) {
      event.preventDefault();
      cancel();
      if (Date.now() - pressedAt < 1000) return; // the long press already opened it
      showAt(node, items, event);
    });
    node.addEventListener("touchstart", function (event) {
      var touch = event.touches[0];
      cancel();
      timer = setTimeout(function () {
        timer = null;
        pressedAt = Date.now();
        showAt(node, items, { clientX: touch.clientX, clientY: touch.clientY, target: event.target });
      }, 500);
    });
    node.addEventListener("touchmove", cancel);
    node.addEventListener("touchend", function (event) {
      cancel();
      if (Date.now() - pressedAt < 1000) event.preventDefault(); // no click after a long press
    });
    node.addEventListener("keydown", function (event) {
      if (event.key !== "ContextMenu" && !(event.key === "F10" && event.shiftKey)) return;
      event.preventDefault();
      showAt(node, items, null);
    });
  }
  return { on: on, showAt: showAt };
})();
// </LotjMenu>
// LotjIcon(name, group): an icon for a list row (UI-10), a <span class="ico">
// holding the SVG of LotjIconSet[name] (game-icons.net, CC BY 3.0, given to
// pages built with icons = true; the box icon when the name is unknown) in the
// colour of its group (arms, wear, supply, tech, value, misc). Decorative:
// aria-hidden, the row's text says what it is.
function LotjIcon(name, group) {
  var set = typeof LotjIconSet === "object" && LotjIconSet ? LotjIconSet : {};
  var span = document.createElement("span"), body = set[name] || set.item;
  span.className = "ico kind-" + (group || "misc");
  span.setAttribute("aria-hidden", "true");
  if (body) span.innerHTML = '<svg viewBox="0 0 512 512" focusable="false">' + body + "</svg>"; // i18n-ok: SVG markup
  return span;
}
// <LotjScroll>
// Our own scrollbars (live 2026-12-03: the browser's grey bar looked wrong in
// the consoles). OverlayScrollbars 2.17.1 (jsDelivr) draws the bar of every
// [data-scroll] box (data-scroll="xy": both ways; default: up and down only).
// The box stays the scroller (its id, children and scrollTop) and becomes the
// library's viewport inside a host that takes its classes, so the host keeps
// the box's place, size, padding and frame; the host follows the box's
// classes, hidden flag and display. Offline, the boxes keep the browser's bar.
// Smooth (UI-08): a track click glides with the library's ClickScrollPlugin
// (without it a click did nothing, shift+click jumped); the wheel glides with
// Lenis 1.3.30 (MIT) on every box that scrolls up and down; to(box, top) is a
// smooth programmatic jump. A log that writes scrollTop still sticks to the
// bottom: Lenis takes any scroll it did not make as the new place.
var LotjScroll = (function () {
  var BASE = "https://cdn.jsdelivr.net/npm/overlayscrollbars@2.17.1/";
  var GLIDE = "https://cdn.jsdelivr.net/npm/lenis@1.3.30/+esm";
  var BARS = { theme: "os-theme-lotj", autoHide: "leave", autoHideDelay: 700, clickScroll: true };
  // naiveDimensions: the bottom is read from the box on every frame, so lines a
  // log adds are reachable at once. autoRaf: Lenis runs frames only while it moves.
  var WHEEL = { lerp: 0.16, autoRaf: true, naiveDimensions: true };
  var make = null, Glide = null, views = [];
  function axes(view) {
    var on = view.getAttribute("data-scroll") || "y";
    return { x: on.indexOf("x") >= 0 ? "scroll" : "hidden", y: on.indexOf("y") >= 0 ? "scroll" : "hidden" };
  }
  // sync(view): the host's class and hidden flag from the box (written only on
  // a change: no mutation loop). Our viewport mark and Lenis's lenis-* stay on the box.
  function sync(view) {
    var host = view.parentNode;
    var name = view.className.split(/\s+/).filter(function (c) {
      return c && c !== "lotj-scroll-vp" && !/^lenis(-|$)/.test(c);
    }).concat("lotj-scroll").join(" ");
    if (host.className !== name) host.className = name;
    var hidden = view.hidden || getComputedStyle(view).display === "none";
    if (host.hidden !== hidden) host.hidden = hidden;
  }
  function syncAll() { views.forEach(sync); }
  function glide(view) {
    if (!Glide || view.lotjGlide || axes(view).y !== "scroll") return;
    var options = { wrapper: view, content: view, eventsTarget: view };
    for (var key in WHEEL) options[key] = WHEEL[key];
    view.lotjGlide = new Glide(options);
  }
  function wrap(view) {
    if (view.classList.contains("lotj-scroll-vp")) return;
    var top = view.scrollTop, host = document.createElement("div");
    // A floating box (a dropdown) keeps floating: the library's own
    // [data-overlayscrollbars]{position:relative} loads after the page's CSS.
    var place = getComputedStyle(view).position;
    if (/^(absolute|fixed|sticky)$/.test(place)) host.style.setProperty("position", place, "important");
    view.parentNode.insertBefore(host, view);
    host.appendChild(view);
    view.classList.add("lotj-scroll-vp");
    view.scrollTop = top;
    views.push(view);
    sync(view);
    make({ target: host, elements: { viewport: view } }, { overflow: axes(view), scrollbars: BARS });
    glide(view);
    sideways(view);
  }
  // sideways(view): UI-17 (live 2026-12-06: the skills row hid four groups) a
  // box that only scrolls sideways takes the up/down wheel; a sideways wheel (a
  // trackpad) and a finger stay the browser's; at an end the page scrolls on.
  function sideways(view) {
    var on = axes(view);
    if (on.x !== "scroll" || on.y !== "hidden") return;
    view.addEventListener("wheel", function (event) {
      if (Math.abs(event.deltaY) <= Math.abs(event.deltaX)) return;
      var room = view.scrollWidth - view.clientWidth;
      var next = Math.max(0, Math.min(room, view.scrollLeft + event.deltaY));
      if (room <= 0 || next === view.scrollLeft) return;
      view.scrollLeft = next;
      event.preventDefault();
    }, { passive: false });
  }
  function bind() {
    if (make) document.querySelectorAll("[data-scroll]").forEach(wrap);
  }
  function start(lib) {
    make = lib.OverlayScrollbars;
    if (make.plugin && lib.ClickScrollPlugin) make.plugin(lib.ClickScrollPlugin);
    bind();
    // Any attribute may change what hides a box (a class, hidden, or a parent's data-pane).
    new MutationObserver(syncAll).observe(document.body, { attributes: true, subtree: true });
    addEventListener("resize", syncAll);
  }
  // to(view, top): glide there (Lenis, else the browser's smooth scroll).
  function to(view, top) {
    if (view.lotjGlide) view.lotjGlide.scrollTo(top);
    else if (typeof view.scrollTo === "function") view.scrollTo({ top: top, behavior: "smooth" });
    else view.scrollTop = top;
  }
  // The stylesheet and the module both load before any box is wrapped; Lenis
  // joins the boxes wrapped so far, and every box wrapped after it arrives.
  if (document.querySelectorAll("[data-scroll]").length) {
    var waiting = 2, lib = null, link = document.createElement("link");
    var load = typeof LotjImport === "function" ? LotjImport : function (url) { return import(url); };
    var ready = function () { if (--waiting === 0) start(lib); };
    link.rel = "stylesheet";
    link.href = BASE + "styles/overlayscrollbars.min.css";
    link.onload = ready;
    document.head.appendChild(link);
    load(BASE + "+esm").then(function (module) { lib = module; ready(); }, function () {});
    load(GLIDE).then(function (module) { Glide = module.default; views.forEach(glide); }, function () {});
  }
  return { bind: bind, to: to };
})();
// </LotjScroll>
</script>]==]

-- scroll: our scrollbars for a page the kit does not build (the Comms Hub):
-- the CSS and the LotjScroll script, cut from the kit script above, plus
-- LotjFull and LotjTip (full text on hover, hover tips).
local scroll = {
  css = SCROLL_CSS,
  script = "<script>" .. SCRIPT:match("// <LotjScroll>%s(.-)// </LotjScroll>")
    .. SCRIPT:match("// <LotjFull>%s(.-)// </LotjTip>") .. "</script>",
}

-- A floating pad's close key: bindWindow sends window "off", which hides it.
local CLOSE = '<button id="lotj-close" type="button" data-window="off" data-t-aria="kit.close" data-t-title="kit.close">✕</button>'
-- closes(options): a floating pad gets the ✕, unless it is a single key
-- (close = false: the ◈ DECK window, whose key the ✕ covered).
local function closes(options) return options.floating == true and options.close ~= false end
local function bodyClass(options)
  local classes = {}
  if options.aurebesh ~= false then classes[#classes + 1] = "script" end
  if closes(options) then classes[#classes + 1] = "pad" end
  return #classes > 0 and (' class="' .. table.concat(classes, " ") .. '"') or ""
end

-- jsString(text) / jsStrings(table): a JavaScript literal of Lua text, safe
-- inside a <script> ("<" is escaped), and of the flat locale table.
local ESCAPES = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t", ["<"] = "\\u003c" }
local function jsString(text)
  return '"' .. tostring(text):gsub('[%c"\\<]', function(c) return ESCAPES[c] or ("\\u%04x"):format(c:byte()) end) .. '"'
end
local function jsStrings(strings)
  local keys = {}
  for key in pairs(strings) do keys[#keys + 1] = key end
  table.sort(keys)
  local parts = {}
  for _, key in ipairs(keys) do
    local value = strings[key]
    if type(value) == "table" then
      value = "{\"one\":" .. jsString(value.one) .. ",\"other\":" .. jsString(value.other) .. "}"
    else
      value = jsString(value)
    end
    parts[#parts + 1] = jsString(key) .. ":" .. value
  end
  return "{" .. table.concat(parts, ",") .. "}"
end

-- One HTML document: font, theme tokens, kit CSS, the widget's own CSS and
-- body, the strings, then the kit script before the widget's script (a
-- floating pad's ✕ first).
local function page(options)
  local lang = i18n and i18n.lang() or "en"
  return "<!doctype html><html lang=" .. jsString(lang) .. (lookState.clean and " data-clean" or "")
    .. (lookState.read and " data-read" or "") .. "><head><meta charset=\"utf-8\">"
    .. "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><style>"
    .. "@font-face{font-family:\"LotjAurebesh\";src:url(" .. (options.font or "") .. ") format(\"opentype\")}"
    .. cssVars(themeVars(options.theme)) .. CSS .. SCROLL_CSS .. (options.css or "")
    .. "</style></head><body" .. bodyClass(options) .. ">" .. (closes(options) and CLOSE or "") .. options.body
    .. "<script>var LotjStrings=" .. jsStrings(i18n and i18n.strings() or {}) .. ",LotjLang=" .. jsString(lang) .. ";</script>"
    .. (options.icons and iconSet and ("<script>var LotjIconSet=" .. jsStrings(iconSet.icons or {}) .. ";</script>") or "")
    .. SCRIPT .. (options.script or "")
    .. "</body></html>"
end

-- A frameless console window. config: name, title, position, size, zIndex,
-- visible, label (dock icon text), font, theme, css, body, script,
-- aurebesh (false: Basic labels, FND-06), dock ({ add(id, label) }), onMessage(event, data),
-- floating (true: an item or place window that must never dock, see below).
local function appearance(config)
  -- Floating windows: MudForge has no "don't dock" option and its native drag
  -- docks a window dropped near an edge, so the native drag is off
  -- (movable = false) and the page's head grip moves it with moveWidget.
  -- Just the pad: no title bar and no frame border around the casing.
  if config.floating then
    return { showTitleBar = false, movable = false, resizable = true, autoHideSettingsCog = true,
      borderStyle = "none", borderWidth = 0, borderShadow = "none" }
  end
  -- The native title bar drags the window at the client's own speed (a
  -- drag through Lua lagged behind the mouse); it is painted as the hull.
  return {
    showTitleBar = true, autoHideSettingsCog = true,
    titleGradient = "linear-gradient(180deg," .. themeVars(config.theme)["hull-1"] .. ","
      .. themeVars(config.theme)["hull-2"] .. ")",
    titleTextColor = themeVars(config.theme)["hull-ink"],
  }
end

local function window(config)
  local position = { x = config.position.x, y = config.position.y }
  local id = createWidget({
    type = "html", name = config.name, title = config.title,
    -- The native title bar takes TITLE_BAR px of the widget; the casing keeps its full height.
    position = config.position,
    size = { width = config.size.width, height = config.size.height + (config.floating and 0 or TITLE_BAR) },
    zIndex = config.zIndex, visible = config.visible,
    transparent = true,
    appearance = appearance(config),
  })
  if not id then return nil end

  registerWidgetEvent(id, "move", function(event)
    if type(event) == "table" and tonumber(event.x) and tonumber(event.y) then
      position.x, position.y = tonumber(event.x), tonumber(event.y)
    end
  end)
  registerWidgetEvent(id, "luamsg", function(message)
    if type(message) ~= "table" then return end
    local data = type(message.data) == "table" and message.data or {}
    if message.event == "grip" then
      local dx, dy = tonumber(data.dx), tonumber(data.dy)
      if dx and dy then
        position.x, position.y = math.max(0, position.x + dx), math.max(0, position.y + dy)
        moveWidget(id, position.x, position.y)
      end
    elseif message.event == "locale" then
      if i18n then i18n.detected(data.lang) end
    elseif message.event == "window" then
      if data.action == "dock" and config.dock then
        config.dock.add(id, config.label or config.title)
      elseif data.action == "off" then
        hideWidget(id)
      end
    elseif config.onMessage then
      config.onMessage(message.event, data)
    end
  end)
  setWidgetProperty(id, "content", page(config))
  targets[#targets + 1] = id

  return {
    id = id,
    post = function(message) sendWidgetMessage(id, message) end,
    show = function() showWidget(id, true) end,
    hide = function() hideWidget(id) end,
    visible = function() return getWidgetProperty(id, "visible") == true end,
    theme = function(name) sendWidgetMessage(id, { event = "theme", vars = themeVars(name) }) end,
    position = function() return position.x, position.y end,
    script = function(on) sendWidgetMessage(id, { event = "script", on = on ~= false }) end,
  }
end

-- localize(html): a page the kit does not build (status bar, event feed,
-- opponent, Comms Hub, navigation) gets the strings and LotjI18n right after
-- <body> (with LotjFull and LotjTip: full text and tips on hover), and its data-t attributes
-- filled just before </body>. The page
-- hands the "i18n" message to LotjI18n.set itself, and its widget must
-- follow(id) to be relabelled.
local I18N_JS = SCRIPT:match("// <LotjI18n>%s(.-)// </LotjI18n>")
  .. SCRIPT:match("// <LotjFull>%s(.-)// </LotjMenu>")
local function localize(html)
  local lang = i18n and i18n.lang() or "en"
  local bundle = "<script>var LotjStrings=" .. jsStrings(i18n and i18n.strings() or {}) .. ",LotjLang="
    .. jsString(lang) .. "; " .. I18N_JS .. "</script>"
  html = html:gsub("<html[^>]*>", function() return "<html lang=" .. jsString(lang) .. ">" end, 1)
  html = html:gsub("<body[^>]*>", function(tag) return tag .. bundle end, 1)
  return (html:gsub("</body>", function() return "<script>LotjI18n.apply();</script></body>" end, 1))
end

-- language(port): see "Strings" at the top. relabel(): every kit window and
-- followed page gets the current strings (after a language change).
-- follow(id): a page built with page() outside window() (the deck) joins relabel.
local function language(port) i18n = port end
-- icons(set): the icon module (src/adapters/ui/lotj-icons.lua); a page asks for it with icons = true.
local function icons(set) iconSet = set end
local function t(key, vars, default)
  if i18n then return i18n.t(key, vars, default) end
  return default or key
end
-- A target may be a function(message): a pad inside the deck (lotj-pad-host.lua).
local function follow(id) if type(id) == "function" or (id and id ~= "") then targets[#targets + 1] = id end end
-- detected(lang): the locale a page reported (bindWindow), for the "auto" language.
local function detected(lang) if i18n then i18n.detected(lang) end end
-- look(state): UI-14 / UI-13, { clean = bool, read = bool }: pages built
-- from now on start in it, and every kit window and followed page gets it now.
local function look(state)
  state = type(state) == "table" and state or {}
  lookState = { clean = state.clean == true, read = state.read == true }
  local message = { event = "look", clean = lookState.clean, read = lookState.read }
  for _, id in ipairs(targets) do
    if type(id) == "function" then id(message) else sendWidgetMessage(id, message) end
  end
end
local function relabel()
  if not i18n then return end
  local message = { event = "i18n", lang = i18n.lang(), strings = i18n.strings() }
  for _, id in ipairs(targets) do
    if type(id) == "function" then id(message) else sendWidgetMessage(id, message) end
  end
end

return { window = window, page = page, themeVars = themeVars, THEMES = THEMES, scroll = scroll,
  language = language, icons = icons, follow = follow, look = look, detected = detected, relabel = relabel, jsString = jsString, t = t, localize = localize }
