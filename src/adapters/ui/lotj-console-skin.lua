-- lotj-console-skin.lua
-- Console look for the widgets that predate the UI kit (Navigation, Comms
-- Hub, status bar): the same neutral console as the kit windows. That means
-- green-phosphor text on a dark CRT with scanlines, hull-coloured header strips,
-- square lit keys and a mono typeface, with the native title bar painted as
-- the hull. It only adds CSS after each page's own, so the pages' markup and
-- scripts do not change.
--   skin.apply(html) -> html with the console CSS before its first </style>
--   skin.appearance  -> createWidget appearance for the native title bar
--   skin.themed(pad) -> a frameless skin in a deck theme's colours,
--     with a drag strip (apply, appearance, move(id, data))

-- Host port (QA-07): the DEV harness supplies recorders through LotjHost.
local host = LotjHost or {}
local moveWidget = host.moveWidget or moveWidget

local CSS = [==[
/* LotJ console skin (lotj-console-skin.lua) */
:root{color-scheme:dark;
  --ink:#a8e86a;--muted:#6f9a4a;--edge:#3f5a2a;--mint:#d8ffa8;--amber:#ffb13b;--blue:#8cc4ff;
  --lotj-bg:#070a05;--lotj-card:#0d140a;--lotj-border:#3f5a2a;--lotj-text:#a8e86a;
  --lotj-muted:#6f9a4a;--lotj-accent:#d8ffa8;--lotj-warn:#ffb13b;--lotj-danger:#ff5a45}
html,body{background:radial-gradient(ellipse at 50% 40%,#1d2a14 0%,#0d140a 70%,#070a05 100%)!important;
  color:var(--ink)!important;font-family:"Share Tech Mono",Consolas,"Courier New",monospace!important;
  text-shadow:0 0 4px rgba(168,232,106,.35)}
body::after{content:"";position:fixed;inset:0;pointer-events:none;z-index:99;
  background:repeating-linear-gradient(0deg,rgba(0,0,0,.22) 0 1px,transparent 1px 3px)}
header,.tabs{background:linear-gradient(180deg,#8d8778,#6f6a5e)!important;color:#2a2822!important;
  border-bottom:2px solid #2b2a27!important;text-shadow:none}
button,.tab,.tool,.contact,.sector,.badge,.map-info,.target,.radar,.sky{border-radius:3px!important}
.tab,.tool{border:1px solid #3f5a2a!important;color:#070a05!important;text-shadow:none!important;
  background:linear-gradient(180deg,#8ff06a,#3fae3a)!important;
  box-shadow:0 0 6px rgba(168,232,106,.45),inset 0 1px 0 rgba(255,255,255,.45),0 2px 0 rgba(0,0,0,.6)!important}
.tab:not(.active):not([aria-selected="true"]){filter:saturate(.35) brightness(.75)}
.tabs{display:flex!important;flex-wrap:wrap!important;gap:3px!important;padding:4px!important}
.tabs .tab{padding:2px 7px!important;font-size:10px!important;min-height:0!important;line-height:16px}
.tab.active,.tab[aria-selected="true"],.tool.primary{filter:none;outline:1px solid #d8ffa8}
.tool.ready{background:linear-gradient(180deg,#ffd27a,#ff9a1f)!important}
.radar{background:radial-gradient(ellipse at 50% 67%,#1d2a14 0%,#0d140a 45%,#070a05 85%)!important}
.contact,.target,.map-info,.radar,.sky,.gauge-bar{border-color:#3f5a2a!important;background-color:#0d140a!important}
.contact[aria-pressed="true"],.sector[aria-pressed="true"]{border-color:#d8ffa8!important;background:#1d2a14!important}
.gauge-fill.hp,.gauge-fill.hull{background:#8ff06a!important}
.gauge-fill.mv,.gauge-fill.energy{background:#ffb13b!important}
.gauge-fill.force,.gauge-fill.shield{background:#5aa8ff!important}
.msg .ch,.msg .sender,.label{color:var(--muted)!important}
.unread-badge{background:#ff5a45!important;color:#070a05!important;border-radius:2px!important}
]==]

local HULL = { ["hull-1"] = "#8d8778", ["hull-2"] = "#6f6a5e", ["hull-ink"] = "#2a2822" }

local appearance = {
  autoHideSettingsCog = true,
  titleGradient = "linear-gradient(180deg," .. HULL["hull-1"] .. "," .. HULL["hull-2"] .. ")",
  titleTextColor = HULL["hull-ink"],
}

local function insert(html, css)
  local at = html:find("</style>", 1, true)
  if not at then return html end
  return html:sub(1, at - 1) .. css .. html:sub(at)
end

local function apply(html) return insert(html, CSS) end

-- The neutral console's colours in CSS, and the pad token each one is.
local TOKENS = {
  { "rgba(168,232,106,.45)", "ph-glow" }, { "rgba(168,232,106,.35)", "ph-glow" },
  { "#a8e86a", "ph" }, { "#6f9a4a", "ph-dim" }, { "#3f5a2a", "ph-edge" }, { "#d8ffa8", "ph-hi" },
  { "#070a05", "scr-3" }, { "#0d140a", "scr-2" }, { "#1d2a14", "scr-1" },
  { "#8d8778", "hull-1" }, { "#6f6a5e", "hull-2" }, { "#2a2822", "hull-ink" }, { "#2b2a27", "bezel" },
  { "#8ff06a", "soft-1" }, { "#3fae3a", "soft-2" },
}

-- Bare windows (deck on): no title bar or border; a hull strip on top is
-- the grip. It posts "grip" deltas; skin.move(id, data) moves the widget.
local GRIP = [==[
<!-- i18n-ok: English until LotjI18n (a localized page) relabels them -->
<div id="lotj-grip" title="Drag to move" data-t-title="deck.drag"></div><!-- i18n-ok -->
<button id="lotj-close" type="button" title="Close" aria-label="Close" data-t-title="kit.close" data-t-aria="kit.close">✕</button><!-- i18n-ok -->
<script>
(function () {
  var grip = document.getElementById("lotj-grip"), last = null;
  // ✕: the pad closes (Lua hides it); its dock key opens it again.
  var closer = document.getElementById("lotj-close");
  closer.addEventListener("pointerdown", function (event) { event.stopPropagation(); });
  closer.addEventListener("click", function () { mudforge.send("close", {}); });
  grip.addEventListener("pointerdown", function (event) {
    last = { x: event.screenX, y: event.screenY };
    if (grip.setPointerCapture) grip.setPointerCapture(event.pointerId);
    event.preventDefault();
  });
  grip.addEventListener("pointermove", function (event) {
    if (!last) return;
    var dx = event.screenX - last.x, dy = event.screenY - last.y;
    last = { x: event.screenX, y: event.screenY };
    if (dx || dy) mudforge.send("grip", { dx: dx, dy: dy });
  });
  grip.addEventListener("pointerup", function () { last = null; });
})();
</script>]==]

-- build(pad): the console CSS in a deck theme's pad tokens, plus the strip.
local function build(pad)
  local css = CSS
  for _, pair in ipairs(TOKENS) do
    local value = pad and pad[pair[2]]
    if value then css = css:gsub(pair[1]:gsub("[%(%)%.%%%+%-%*%?%[%^%$]", "%%%0"), (value:gsub("%%", "%%%%"))) end
  end
  local hull1 = pad and pad["hull-1"] or "#8d8778"
  local hull2 = pad and pad["hull-2"] or "#6f6a5e"
  -- MudForge lays its own 20 px top-edge handle over a frameless widget (with
  -- movable = false it only swallows the mouse), so that band is plain hull
  -- and the strip sits just under it.
  css = css .. "#lotj-grip{position:fixed;top:20px;left:0;right:0;height:14px;z-index:100;cursor:move;"
    .. "background:repeating-linear-gradient(90deg,#00000040 0 1px,transparent 1px 5px),linear-gradient(180deg," .. hull1 .. "," .. hull2 .. ")}"
    -- Left of MudForge's settings gear (24x24 at right-56, top+4; mudforge-feedback 4.10).
    .. "#lotj-close{position:fixed;top:18px;right:68px;width:26px;height:18px;z-index:101;padding:0;cursor:pointer;"
    .. "font:bold 11px/16px monospace;color:#1a1712;background:" .. hull1 .. ";border:1px solid " .. hull2 .. ";border-radius:3px}"
    .. "#lotj-close:hover,#lotj-close:focus-visible{background:#ff6a4d;outline:none}"
    -- A 44px touch target around the small key (live 2026-12-03 nit).
    .. "#lotj-close::before{content:\"\";position:absolute;inset:-13px -9px}"
    .. "body{padding-top:16px!important}html{border:3px solid " .. hull2 .. ";border-top:20px solid " .. hull1
    .. ";box-sizing:border-box;height:100%}"
  return css
end

-- themed(pad): the skin in a deck theme's pad tokens
-- (src/domain/deck-themes.lua), frameless, with a drag strip.
-- skin.retheme(pad) swaps the colours (redraw the pages to show it).
local function themed(pad)
  local css = build(pad)
  local places = {}
  local skin = {
    appearance = { showTitleBar = false, movable = false, resizable = true, autoHideSettingsCog = true,
      borderStyle = "none", borderWidth = 0, borderShadow = "none" },
    CSS = css,
  }
  function skin.retheme(newPad) css = build(newPad); skin.CSS = css end
  function skin.apply(html)
    local styled = insert(html, css)
    local at = styled:find("<body[^>]*>")
    if not at then return styled end
    local close = styled:find(">", at, true)
    return styled:sub(1, close) .. GRIP .. styled:sub(close + 1)
  end
  -- place(id, x, y): put a window where its drags start from. MudForge
  -- restores a saved spot over createWidget's position and no call reads a
  -- widget's place, so the pad is placed on load and tracked from there.
  function skin.place(id, x, y)
    x, y = tonumber(x), tonumber(y)
    if not id or not x or not y then return false end
    places[id] = { x = x, y = y }
    moveWidget(id, x, y)
    return true
  end
  -- move(id, data): a drag on the strip; never off the top or left edge.
  function skin.move(id, data)
    local dx, dy = tonumber(type(data) == "table" and data.dx), tonumber(type(data) == "table" and data.dy)
    if not dx or not dy then return false end
    local place = places[id] or { x = 0, y = 0 }
    places[id] = place
    place.x, place.y = math.max(0, place.x + dx), math.max(0, place.y + dy)
    moveWidget(id, place.x, place.y)
    return true
  end
  return skin
end

return { apply = apply, appearance = appearance, CSS = CSS, themed = themed }
