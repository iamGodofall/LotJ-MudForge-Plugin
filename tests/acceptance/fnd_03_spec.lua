-- FND-03 acceptance: after loading, the plugin leaves only MudForge hooks and
-- its metadata as globals; modules talk through the event bus
-- (src/application/event-bus.lua, spec in tests/application/event_bus_spec.lua).
local fake_host = dofile("tests/support/fake_host.lua")

local HOOKS = { plugin = true, init = true, onConnect = true, onDisconnect = true, onLine = true,
  onCommand = true, onSend = true, onSaveState = true, cleanup = true }

local host = fake_host.new()
host.loadPlugin()
local extra = {}
for name in pairs(host.env) do
  if not HOOKS[name] then extra[#extra + 1] = name end
end
table.sort(extra)
assert(#extra == 0, "globals besides MudForge hooks: " .. table.concat(extra, ", "))

-- The hooks still reach every panel through the bus.
host.post("lotj-comms-hub", "ready", {})
host.line("You say 'Ready.'")
assert(host.last("lotj-comms-hub", "chatMessage").msg.text == "Ready.", "line -> Comms Hub")
host.gmcp("Char.Vitals", { hp = 1, maxHp = 2 })
assert(host.last("lotj-status-bar", "vitals").view.hp.text == "1/2", "Char.Vitals -> status bar")
host.gmcp("Char.Chat", { commChannel = "7" })
assert(host.last("lotj-status-bar", "comlink").channel.name == "7", "Char.Chat -> status bar")
host.session.connected = false
host.env.onDisconnect(host.session.id)
assert(host.last("lotj-status-bar", "enemyInfo").visible == false, "disconnect -> status bar")
assert(#host.sends == 0)
print("PASS: FND-03 only MudForge hooks are global; panels are fed through the bus")
