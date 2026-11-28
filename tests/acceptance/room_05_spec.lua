-- ROOM-05 acceptance: numpad movement and Ctrl+numpad scan are addMacro
-- bindings (never addAlias), with the upstream mapping, switched by lotj-set.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new({ tables = { ["lotj-settings"] = { numpad_movement = true } } })
host.loadPlugin()
for _, call in ipairs(host.calls) do assert(call[1] ~= "addAlias", "addMacro, não addAlias") end
assert(host.press("Numpad 8") and host.sends[1] == "north")
assert(host.press("NumpadAdd") and host.sends[2] == "up")
assert(host.press("Ctrl+Numpad 4") == false, "scan is off by default")
host.commands["lotj-set"]("numpad_scanning on")
assert(host.press("Ctrl+Numpad 4") and host.sends[3] == "scan west")
assert(host.press("Ctrl+Numpad 5") and host.sends[4] == "l")
host.commands["lotj-set"]("numpad_movement off")
assert(host.press("Numpad 8") == false and #host.sends == 4)
print("PASS: ROOM-05 numpad movement and scan through addMacro")
