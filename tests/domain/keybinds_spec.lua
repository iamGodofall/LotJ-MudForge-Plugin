-- Key bindings (src/domain/keybinds.lua, ROOM-05, COMMS-03): the upstream Mudlet keys.
local keys = dofile("src/domain/keybinds.lua")

local byKey = {}
for _, binding in ipairs(keys.list) do
  assert(byKey[binding.key] == nil, "one binding per key: " .. binding.key)
  byKey[binding.key] = binding
end
assert(byKey["Numpad 7"].command == "northwest" and byKey["Numpad 3"].command == "southeast")
assert(byKey["NumpadSubtract"].command == "down" and byKey["NumpadAdd"].command == "up")
assert(byKey["Numpad 5"] == nil, "upstream binds nothing on keypad 5 for movement")
assert(byKey["Ctrl+Numpad 8"].command == "scan north" and byKey["Ctrl+Numpad 5"].command == "l")
assert(byKey["Ctrl+NumpadAdd"].command == "scan up")
assert(byKey["Alt+1"].tab == 1 and byKey["Alt+0"].tab == 10)
local count = { numpad_movement = 0, numpad_scanning = 0, chat_tab_keys = 0 }
for _, binding in ipairs(keys.list) do count[binding.setting] = count[binding.setting] + 1 end
assert(count.numpad_movement == 10 and count.numpad_scanning == 11 and count.chat_tab_keys == 10)
print("PASS: numpad movement, Ctrl+numpad scan and Alt+1..0 match upstream")
