-- Re-test of PR #263 on the live client (2026-12-03): what still failed.
-- Drives the whole plugin on the fake host; the cards carry the evidence.
local fake_host = dofile("tests/support/fake_host.lua")
local D = "lotj-deck"

do -- 8 · UTIL-07: with the deck off, MudForge clears its prompt after the command ran,
  -- so /lotj-paste's prefill comes on a short timer, after that clear.
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.commands["lotj-layout"]("off")
  local function filled()
    for _, text in ipairs(host.prompts) do if text == "x" then return true end end
    return false
  end
  host.commands["lotj-paste"]("plain x")
  assert(not filled(), "not while the command still runs")
  host.fireTimers()
  assert(filled(), "MudForge's prompt gets it once the command is done")
  print("PASS: 8 · lotj-paste fills MudForge's prompt after it clears")
end

do -- 6 · QA-05: every floating pad has a ✕ in its top strip, and its dock key toggles it
  local host = fake_host.new({ window = { width = 1072, height = 837 } })
  host.loadPlugin()
  host.post(D, "ready", {})
  local pads = {
    { key = "datapad", id = "lotj-datapad" },
    { key = "help", id = "lotj-holocron" },
    { key = "map", id = "lotj-holomap" },
    { id = "lotj-station-console" }, -- opened by the helm's ENG key: the ✕ only
  }
  for _, pad in ipairs(pads) do
    local content = host.widgets[pad.id].content or host.widgets[pad.id].properties and host.widgets[pad.id].properties.content
    assert(type(content) == "string" and content:find('id="lotj-close"', 1, true)
      and content:find('data-window="off"', 1, true), pad.id .. ": a ✕ in its strip")
    if pad.key then
      host.post(D, "dock", { id = pad.key })
      assert(host.widgets[pad.id].visible == true, pad.key .. " opens it")
      host.post(D, "dock", { id = pad.key })
      assert(host.widgets[pad.id].visible == false, "a second " .. pad.key .. " closes it")
      host.post(D, "dock", { id = pad.key })
    else
      host.widgets[pad.id].visible = true
    end
    host.events[pad.id].luamsg({ event = "window", data = { action = "off" } })
    assert(host.widgets[pad.id].visible == false, pad.id .. ": ✕ closes it")
  end
  print("PASS: 6 · the Datapad, Holocron, Holomap and station console close from a ✕; their dock keys toggle")
end

do -- nits: the ✕ keys take a 44px touch target; the HERE list stays in view under a long description
  -- Re-test of b9a3c1d (live 2026-12-03): MudForge's own settings gear (24x24 at right-56, top+4,
  -- invisible until hover) took the pad ✕'s click, and the ✕ on the ◈ DECK window covered its key.
  local GEAR = { left = -56, right = -32, top = 4, bottom = 28 } -- x from the widget's right edge
  local function px(rule, name) return tonumber(rule:match("[;{]" .. name .. ":(%-?%d+)px")) end
  -- box(css): the ✕'s hit box, x from the right edge, from its rule and its ::before inset.
  local function box(css)
    local rule = css:match("#lotj%-close{[^}]*}")
    local hit = css:match("#lotj%-close::before{[^}]*}")
    local t, r, b, l = hit:match("inset:%-(%d+)px %-(%d+)px %-(%d+)px %-(%d+)px")
    if not t then t, r = hit:match("inset:%-(%d+)px %-(%d+)px"); b, l = t, r end
    local top, right, width, height = px(rule, "top"), px(rule, "right"), px(rule, "width"), px(rule, "height")
    return { left = -(right + width + tonumber(l)), right = -right + tonumber(r),
      top = top - tonumber(t), bottom = top + height + tonumber(b) }
  end
  local function clear(a, g) return a.right <= g.left or a.left >= g.right or a.bottom <= g.top or a.top >= g.bottom end
  local skin = dofile("src/adapters/ui/lotj-console-skin.lua")
  local themed = skin.themed and skin.themed({ ["hull-1"] = "#888", ["hull-2"] = "#444" }) or skin
  local hub = box(themed.CSS or themed.css or "")
  assert(clear(hub, GEAR), "Comms Hub / Navigation ✕: clear of MudForge's gear")
  assert(hub.right - hub.left >= 44 and hub.bottom - hub.top >= 44, "Comms Hub / Navigation ✕: 44px hit area")
  local kit = io.open("src/adapters/ui/lotj-ui-kit.lua"):read("*a")
  local pad = box(kit)
  assert(clear(pad, GEAR), "pad ✕: clear of MudForge's gear")
  -- The head row ends at 6 (case) + 8 (padding) + 20 (head) = 34px; the next row starts 8px lower.
  assert(pad.bottom <= 42, "pad ✕: its hit area stays in the head row")
  assert(pad.right - pad.left >= 44 and pad.bottom - pad.top >= 40, "pad ✕: a large hit area")
  -- The ◈ DECK window is a single key: no ✕, and the key starts below the gear.
  local host = fake_host.new()
  host.loadPlugin()
  host.commands["lotj-layout"]("off")
  local icon = host.widgets["lotj-deck-icon"]
  assert(not icon.properties.content:find('id="lotj-close"', 1, true), "the ◈ DECK window has no ✕")
  local lua = io.open("src/lotj.lua"):read("*a")
  local padTop = tonumber(lua:match("%.deck%-icon{[^}]*padding%-top:(%d+)px"))
  assert(padTop and 6 + padTop >= GEAR.bottom + 2, "the DECK key starts below MudForge's gear")
  assert(icon.config.size.height >= 6 + padTop + 49 + 6 + 6, "the DECK key fits under it (case inset, padding, key, padding, inset)")
  local deck = io.open("src/adapters/ui/lotj-deck.lua"):read("*a")
  assert(deck:match("%.room%-card{[^}]*display:flex[^}]*flex%-direction:column"), "the room card stacks its parts")
  assert(deck:match("%.room%-desc{[^}]*overflow:auto") and deck:match("%.room%-desc{[^}]*flex:0 1 auto"),
    "a long description scrolls inside the card")
  assert(tonumber(deck:match("%.room%-desc{[^}]*min%-height:(%d+)px")) >= 70, "at least 5 description lines show")
  assert(deck:match("%.here{[^}]*flex:0 0 auto"), "the HERE list keeps its height")
  print("PASS: nits · ✕ keys clear of MudForge's gear and of their window's keys; HERE in view")
end
