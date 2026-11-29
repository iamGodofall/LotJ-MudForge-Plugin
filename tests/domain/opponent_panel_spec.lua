-- Opponent panel rules (src/domain/opponent-panel.lua, HUD-04).
local panel = dofile("src/domain/opponent-panel.lua")
local hud = dofile("src/domain/vitals-hud.lua")

local view = panel.view(hud.enemy({ name = "&Ra &Wstormtrooper", percent = 42 }))
assert(view.visible == true and view.name == "a stormtrooper" and view.pct == 42 and view.band == "mid")
assert(view.text == "a stormtrooper - 42%")
assert(panel.view(hud.enemy({ name = "x", percent = 80 })).band == "high")
assert(panel.view(hud.enemy({ name = "x", percent = 25 })).band == "low")
assert(panel.view(hud.enemy({ name = "x", percent = 50 })).band == "mid")
view = panel.view(nil)
assert(view.visible == false and view.name == nil, "no opponent, hidden panel")
assert(panel.view(hud.enemy({})).visible == false)

-- Actions: a fixed list of direct combat commands from the help reference.
assert(#panel.ACTIONS == 6)
local ids = {}
for _, action in ipairs(panel.ACTIONS) do
  ids[#ids + 1] = action.id
  assert(action.label and action.topic and panel.command(action.id) == action.command)
end
assert(table.concat(ids, ",") == "kick,bash,disarm,gouge,flurry,flee")
assert(panel.command("kill") == nil and panel.command(nil) == nil and panel.command("kick; quit") == nil)
print("PASS: opponent panel shows the stripped name, a bar band and sourced actions")
