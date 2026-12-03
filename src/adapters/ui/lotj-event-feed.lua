-- lotj-event-feed.lua (HUD-02)
-- Transparent HTML widget: floating damage numbers, a hurt flash and toasts,
-- plus a button that collapses MudForge's terminal. The page only draws what
-- the event-feed use case sends; it keeps at most 6 numbers and 4 toasts.

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local registerWidgetEvent = host.registerWidgetEvent or registerWidgetEvent
local sendWidgetMessage = host.sendWidgetMessage or sendWidgetMessage

local widget, ready, handlers = nil, false, {}

local PAGE = [[
<!DOCTYPE html>
<html><head><meta charset="UTF-8"><style>
  :root { --lotj-text: #F1F5F9; --lotj-muted: #94A3B8; --lotj-accent: #22D3EE; --lotj-warn: #F59E0B;
          --lotj-hurt: #F87171; --lotj-card: rgba(15,23,42,0.86); --lotj-border: #334155; }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  html, body { height: 100%; background: transparent; overflow: hidden; }
  body { font-family: "JetBrains Mono", ui-monospace, monospace; font-size: 11px; color: var(--lotj-text); position: relative; }
  #flash { position: absolute; inset: 0; pointer-events: none; opacity: 0; border-radius: 4px; }
  #flash.hit-a { animation: lotj-hurt-a .3s ease-out 1; }
  #flash.hit-b { animation: lotj-hurt-b .3s ease-out 1; }
  @keyframes lotj-hurt-a { 0% { opacity: 1; box-shadow: inset 0 0 18px 4px var(--lotj-hurt); } 100% { opacity: 0; } }
  @keyframes lotj-hurt-b { 0% { opacity: 1; box-shadow: inset 0 0 18px 4px var(--lotj-hurt); } 100% { opacity: 0; } }
  #numbers { position: absolute; left: 8px; bottom: 30px; width: 46%; height: 70%; pointer-events: none; }
  .num { position: absolute; bottom: 0; font-weight: bold; font-size: 15px; text-shadow: 0 0 3px #000;
         animation: lotj-rise 1.2s ease-out forwards; }
  .num.dealt { color: var(--lotj-warn); } .num.taken { color: var(--lotj-hurt); }
  .num.miss { color: var(--lotj-muted); font-size: 12px; } .num.dodge { color: var(--lotj-accent); font-size: 12px; }
  @keyframes lotj-rise { from { transform: translateY(0); opacity: 1; } to { transform: translateY(-60px); opacity: 0; } }
  #toasts { position: absolute; right: 6px; top: 6px; width: 52%; display: flex; flex-direction: column; gap: 3px; }
  .toast { background: var(--lotj-card); border: 1px solid var(--lotj-border); border-left: 3px solid var(--lotj-accent);
           padding: 3px 6px; border-radius: 3px; }
  #terminal-toggle { position: absolute; left: 6px; bottom: 4px; min-height: 22px; padding: 2px 8px; cursor: pointer;
           font: inherit; color: var(--lotj-text); background: var(--lotj-card); border: 1px solid var(--lotj-border); border-radius: 3px; }
  /* The toggle shows only while the pointer is over the feed (it sat on the terminal). */
  #terminal-toggle { opacity: 0; transition: opacity .15s; }
  body:hover #terminal-toggle, #terminal-toggle:focus-visible { opacity: 1; }
  #terminal-toggle:focus-visible { outline: 2px solid var(--lotj-accent); }
  @media (prefers-reduced-motion: reduce) {
    #flash.hit-a, #flash.hit-b { animation: none; opacity: 1; box-shadow: inset 0 0 0 2px var(--lotj-hurt); }
    .num { animation: none; position: static; display: inline-block; margin-right: 6px; }
  }
  @media (pointer: coarse) { #terminal-toggle { min-height: 44px; } }
</style></head><body>
<div id="flash"></div>
<div id="numbers" aria-hidden="true"></div>
<div id="toasts" role="status" aria-live="polite"></div>
<button id="terminal-toggle" type="button" aria-pressed="false" data-t="feed.hide" data-t-tip="feed.toggle.tip"></button>
<script>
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
  var MAX_NUMBERS = 6, MAX_TOASTS = 4, NUMBER_MS = 1200, TOAST_MS = 5000, FLASH_GAP_MS = 350;
  var flash = document.getElementById("flash");
  var numbers = document.getElementById("numbers");
  var toasts = document.getElementById("toasts");
  var toggle = document.getElementById("terminal-toggle");
  var lastFlash = -FLASH_GAP_MS, flashAlt = false, toastTimers = {};
  function drop(el) { if (el.parentNode) el.parentNode.removeChild(el); }
  function showEffect(effect) {
    if (effect.type === "flash") {
      // At most about three flashes a second (WCAG 2.3.1).
      var now = Date.now();
      if (now - lastFlash < FLASH_GAP_MS) return;
      lastFlash = now;
      flashAlt = !flashAlt;
      flash.className = flashAlt ? "hit-a" : "hit-b";
      return;
    }
    if (effect.type !== "number") return;
    var el = document.createElement("div");
    el.className = "num " + effect.tone;
    el.textContent = effect.text;
    el.style.left = (numbers.children.length * 14 % 70) + "%";
    numbers.appendChild(el);
    while (numbers.children.length > MAX_NUMBERS) drop(numbers.children[0]);
    setTimeout(function() { drop(el); }, NUMBER_MS);
  }
  function showToast(toast) {
    var id = "toast-" + toast.key;
    var el = document.getElementById(id);
    if (!el) {
      el = document.createElement("div");
      el.id = id;
      el.className = "toast " + toast.tone;
      toasts.appendChild(el);
      while (toasts.children.length > MAX_TOASTS) drop(toasts.children[0]);
    }
    el.textContent = toast.count > 1 ? toast.text + " ×" + toast.count : toast.text;
    clearTimeout(toastTimers[id]);
    toastTimers[id] = setTimeout(function() { drop(el); delete toastTimers[id]; }, TOAST_MS);
  }
  var collapsedNow = false;
  function showTerminal(collapsed) {
    collapsedNow = collapsed;
    toggle.textContent = LotjI18n.t(collapsed ? "feed.show" : "feed.hide");
    toggle.setAttribute("aria-pressed", collapsed ? "true" : "false");
  }
  toggle.addEventListener("click", function() { mudforge.send("toggleTerminal", {}); });
  LotjOnMessage(function(data) {
    if (!data) return;
    if (data.event === "effect" && data.effect) showEffect(data.effect);
    if (data.event === "toast" && data.toast) showToast(data.toast);
    if (data.event === "terminal") showTerminal(data.collapsed === true);
    if (data.event === "i18n") { LotjI18n.set(data.lang, data.strings); showTerminal(collapsedNow); }
  });
  mudforge.send("ready", { widget: "lotj-event-feed" });
</script>
</body></html>]]

-- init(id, { ready = fn, toggleTerminal = fn, localize = fn(html) }): fill the
-- page and listen. localize: the UI kit's (I18N-02).
local function init(id, callbacks)
  widget, ready, handlers = id, false, callbacks or {}
  if not id or id == "" then return end
  registerWidgetEvent(id, "luamsg", function(m)
    if widget ~= id then return end
    if m.event == "ready" then
      -- Never set the content again here: that reloads the page and loops.
      ready = true
      if handlers.ready then handlers.ready() end
    elseif m.event == "toggleTerminal" then
      if handlers.toggleTerminal then handlers.toggleTerminal() end
      focusPrompt()
    end
  end)
  setWidgetProperty(id, "content", handlers.localize and handlers.localize(PAGE) or PAGE)
end

-- publish(message): effects are momentary, so nothing is queued before the page is ready.
local function publish(message)
  if widget and ready then sendWidgetMessage(widget, message) end
end

return { init = init, publish = publish }
