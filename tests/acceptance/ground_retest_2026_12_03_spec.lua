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
  local skin = dofile("src/adapters/ui/lotj-console-skin.lua")
  local themed = skin.themed and skin.themed({ ["hull-1"] = "#888", ["hull-2"] = "#444" }) or skin
  local css = themed.CSS or themed.css or ""
  local function hit(rule)
    local top, right = rule:match("inset:%-(%d+)px %-(%d+)px")
    return tonumber(top), tonumber(right)
  end
  local top, side = hit(css:match("#lotj%-close::before{[^}]*}") or "")
  assert(top and 18 + 2 * top >= 44 and 26 + 2 * side >= 44, "Comms Hub / Navigation ✕: 44px hit area")
  local kit = io.open("src/adapters/ui/lotj-ui-kit.lua"):read("*a")
  top, side = hit(kit:match("#lotj%-close::before{[^}]*}") or "")
  assert(top and 20 + 2 * top >= 44 and 26 + 2 * side >= 44, "kit pad ✕: 44px hit area")
  local deck = io.open("src/adapters/ui/lotj-deck.lua"):read("*a")
  assert(deck:match("%.room%-card{[^}]*display:flex[^}]*flex%-direction:column"), "the room card stacks its parts")
  assert(deck:match("%.room%-desc{[^}]*overflow:auto") and deck:match("%.room%-desc{[^}]*flex:0 1 auto"),
    "a long description scrolls inside the card")
  assert(deck:match("%.here{[^}]*flex:0 0 auto"), "the HERE list keeps its height")
  print("PASS: nits · 44px ✕ targets, HERE in view under a long description")
end
