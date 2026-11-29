-- HUD-04 acceptance: the opponent panel shows the Char.Enemy name without
-- colour codes and a bar, and its buttons send only sourced direct commands.
-- Still to check in MudForge: real Char.Enemy packets and the buttons in combat.
local fake_host = dofile("tests/support/fake_host.lua")
local PANEL = "lotj-opponent"

local host = fake_host.new()
host.loadPlugin()
local widget = assert(host.widgets[PANEL], "opponent widget created")
assert(widget.visible == false, "hidden until there is an opponent")
local content = widget.properties.content
for _, id in ipairs({ "kick", "bash", "disarm", "gouge", "flurry", "flee" }) do
  assert(content:find('data-mud-action="opponent" data-mud-data="' .. id .. '"', 1, true), id .. " button")
end
host.post(PANEL, "ready")

host.gmcp("Char.Enemy", { name = "&Ra &Wstormtrooper", percent = 42 })
assert(widget.visible == true, "an opponent shows the panel")
local view = host.last(PANEL, "opponent").view
assert(view.name == "a stormtrooper" and view.pct == 42 and view.band == "mid")
assert(host.last("lotj-status-bar", "enemyInfo").enemy.text == "a stormtrooper - 42%", "the status bar still gets it")

local action = host.events[PANEL].action
action({ action = "opponent", data = "kick" })
assert(host.sends[#host.sends] == "kick")
action({ action = "opponent", data = "kill a stormtrooper" })
action({ action = "other", data = "flee" })
assert(#host.sends == 1, "only listed actions are sent")
assert(host.calls[#host.calls][1] == "focusPrompt", "a click returns focus to the prompt")

host.gmcp("Char.Enemy", {})
assert(widget.visible == false and host.last(PANEL, "opponent").view.visible == false, "the fight ends")
action({ action = "opponent", data = "flee" })
assert(#host.sends == 1, "no opponent, no action")

host.gmcp("Char.Enemy", { name = "a droid", percent = 9 })
host.session.connected = false
host.env.onDisconnect(host.session.id)
assert(widget.visible == false, "disconnect hides the panel")
print("PASS: HUD-04 opponent panel shows the stripped name, the bar and sourced actions")
