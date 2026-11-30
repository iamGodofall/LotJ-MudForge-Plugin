-- lotj-console-skin.lua
-- Console look for the widgets that predate the UI kit (Navigation, Comms
-- Hub, status bar): the same neutral console as the kit windows. That means
-- green-phosphor text on a dark CRT with scanlines, hull-coloured header strips,
-- square lit keys and a mono typeface, with the native title bar painted as
-- the hull. It only adds CSS after each page's own, so the pages' markup and
-- scripts do not change.
--   skin.apply(html) -> html with the console CSS before its first </style>
--   skin.appearance  -> createWidget appearance for the native title bar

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

local function apply(html)
  local at = html:find("</style>", 1, true)
  if not at then return html end
  return html:sub(1, at - 1) .. CSS .. html:sub(at)
end

return { apply = apply, appearance = appearance, CSS = CSS }
