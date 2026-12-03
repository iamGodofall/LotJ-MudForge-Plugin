-- Launcher strip through the fake host: always visible, one key per interface,
-- and each key opens its window (nothing else opens by itself).
local fake_host = dofile("tests/support/fake_host.lua")

-- The old base widgets, with the fixed deck switched off (lotj-set deck off).
local host = fake_host.new({ tables = { ["lotj-settings"] = { deck = false } } })
host.loadPlugin()
local L = "lotj-launcher"
local launcher = assert(host.widgets[L], "launcher exists")
assert(launcher.visible ~= false, "the launcher is on screen")
local content = launcher.properties.content
for _, id in ipairs({ "nav", "map", "room", "comms", "console", "datapad", "holocron", "guide", "settings" }) do
  assert(content:find('data-open="' .. id .. '"', 1, true), "key " .. id)
end
for _, name in ipairs({ "lotj-tutorial", "lotj-datapad", "lotj-holocron", "lotj-station-console" }) do
  assert(host.widgets[name].visible == false, name .. " stays closed on load")
end

local opens = {
  guide = "lotj-tutorial", datapad = "lotj-datapad", holocron = "lotj-holocron",
  console = "lotj-station-console", nav = "lotj-navigation", comms = "lotj-comms",
}
for key, name in pairs(opens) do
  host.post(L, "open", { id = key })
  assert(host.widgets[name].visible == true, key .. " opens " .. name)
end
host.post("lotj-room-panel", "window", { action = "dock" })
host.post(L, "open", { id = "room" })
assert(host.widgets["lotj-room-panel"].visible == true, "room key undocks the room panel")
host.post(L, "open", { id = "map" })
host.post(L, "open", { id = "nothing" })
host.post(L, "ready", {})
host.commands["lotj-set"]("aurebesh off")
assert(host.last(L, "script").on == false, "Aurebesh switch reaches the launcher")
assert(#host.sends == 0, "opening windows sends nothing to the game")
print("PASS: launcher keys open every interface")

-- No keys with an opener: no launcher.
local launcherWidget = dofile("tests/support/load_env.lua")("src/adapters/ui/lotj-launcher.lua", setmetatable({}, { __index = _G }))()
assert(launcherWidget.create({ keys = { { id = "x", label = "X" } } }) == nil)
assert(launcherWidget.create({}) == nil)
local failing = launcherWidget.create({ kit = { window = function() return nil end, t = function(key) return key end },
  keys = { { id = "x", label = 'A<"&>', open = function() end } } })
assert(failing == nil, "no window, no launcher")
print("PASS: launcher without keys or window")
