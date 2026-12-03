-- lotj-opponent.lua (HUD-04)
-- Opponent panel: the Char.Enemy name without colour codes, a health bar and
-- quick-action buttons. Buttons are data-mud-action elements: MudForge raises
-- the widget's "action" event with the action id, so the page never builds a
-- command itself.

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local registerWidgetEvent = host.registerWidgetEvent or registerWidgetEvent
local sendWidgetMessage = host.sendWidgetMessage or sendWidgetMessage

local widget, ready = nil, false

local HEAD = [[
<!DOCTYPE html>
<html><head><meta charset="UTF-8"><style>
  :root { --lotj-bg: #0B0F14; --lotj-card: #1E293B; --lotj-border: #334155; --lotj-text: #F1F5F9;
          --lotj-muted: #94A3B8; --lotj-accent: #22D3EE; --lotj-high: #4ADE80; --lotj-mid: #F59E0B; --lotj-low: #F87171; }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body { font-family: "JetBrains Mono", ui-monospace, monospace; font-size: 11px; background: var(--lotj-bg);
         color: var(--lotj-text); padding: 6px; display: flex; flex-direction: column; gap: 5px; }
  .head { display: flex; justify-content: space-between; gap: 6px; align-items: baseline; }
  #opponent-name { font-weight: bold; color: var(--lotj-accent); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  #opponent-pct { color: var(--lotj-muted); }
  .bar { height: 8px; background: var(--lotj-card); border: 1px solid var(--lotj-border); border-radius: 2px; overflow: hidden; }
  #opponent-fill { height: 100%; width: 0; background: var(--lotj-high); transition: width .2s; }
  #opponent-fill.mid { background: var(--lotj-mid); } #opponent-fill.low { background: var(--lotj-low); }
  .actions { display: grid; grid-template-columns: repeat(3, 1fr); gap: 3px; }
  .actions button { font: inherit; color: var(--lotj-text); background: var(--lotj-card); border: 1px solid var(--lotj-border);
         border-radius: 3px; min-height: 24px; cursor: pointer; }
  .actions button:hover { border-color: var(--lotj-accent); }
  .actions button:focus-visible { outline: 2px solid var(--lotj-accent); }
  @media (prefers-reduced-motion: reduce) { #opponent-fill { transition: none; } }
  @media (pointer: coarse) { .actions button { min-height: 44px; } }
</style></head><body>
<div class="head"><span id="opponent-name" data-t="opponent.none"></span><span id="opponent-pct"></span></div>
<div class="bar" role="meter" data-t-aria="opponent.aria" aria-valuemin="0" aria-valuemax="100" id="opponent-bar"><div id="opponent-fill"></div></div>
<div class="actions">
]]

local TAIL = [[
</div>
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
  var nameEl = document.getElementById("opponent-name");
  var pctEl = document.getElementById("opponent-pct");
  var barEl = document.getElementById("opponent-bar");
  var fillEl = document.getElementById("opponent-fill");
  var last = { visible: false };
  function show(view) {
    last = view;
    if (!view.visible) {
      nameEl.textContent = LotjI18n.t("opponent.none");
      pctEl.textContent = "";
      fillEl.style.width = "0%";
      fillEl.className = "";
      barEl.setAttribute("aria-valuenow", "0");
      return;
    }
    nameEl.textContent = view.name;
    pctEl.textContent = view.pct + "%";
    fillEl.style.width = view.pct + "%";
    fillEl.className = view.band;
    barEl.setAttribute("aria-valuenow", String(view.pct));
  }
  LotjOnMessage(function(data) {
    if (data && data.event === "opponent" && data.view) show(data.view);
    if (data && data.event === "i18n") { LotjI18n.set(data.lang, data.strings); show(last); }
  });
  mudforge.send("ready", { widget: "lotj-opponent" });
</script>
</body></html>]]

local function escape(text)
  return (tostring(text):gsub("[&<>\"]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }))
end

local function page(actions)
  local buttons = {}
  for _, action in ipairs(actions) do
    -- The label is opponent.<id> (I18N-02); the tooltip is the game command.
    buttons[#buttons + 1] = ('  <button type="button" data-mud-action="opponent" data-mud-data="%s" title="%s" data-t="opponent.%s"></button>\n')
      :format(escape(action.id), escape(action.command), escape(action.id))
  end
  return HEAD .. table.concat(buttons) .. TAIL
end

-- init(id, actions, { ready = fn, action = fn(id), localize = fn(html) }).
local function init(id, actions, handlers)
  widget, ready = id, false
  if not id or id == "" then return end
  registerWidgetEvent(id, "luamsg", function(m)
    if widget ~= id or m.event ~= "ready" then return end
    -- Never set the content again here: that reloads the page and loops.
    ready = true
    handlers.ready()
  end)
  registerWidgetEvent(id, "action", function(event)
    if widget ~= id then return end
    if type(event) == "table" and event.action == "opponent" then handlers.action(event.data) end
    focusPrompt()
  end)
  setWidgetProperty(id, "content", handlers.localize and handlers.localize(page(actions)) or page(actions))
end

local function publish(view)
  if widget and ready then sendWidgetMessage(widget, { event = "opponent", view = view }) end
end

return { init = init, publish = publish, page = page }
