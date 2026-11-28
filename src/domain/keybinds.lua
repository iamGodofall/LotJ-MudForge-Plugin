-- Key bindings (ROOM-05, COMMS-03). Pure data. Copied from the upstream
-- lotj-mudlet-ui key packages, spelled the way MudForge's addMacro names keys:
--   src/keys/lotj-ui_move     keypad 1-9, minus, plus -> movement
--   src/keys/lotj-ui_scan     ctrl+keypad -> scan <direction>, ctrl+keypad 5 -> l
--   src/keys/lotj-ui_chat-tab alt+1..alt+0 -> chat tab 1..10
-- Each group is switched by one lotj-set setting (FND-06), off by default as upstream.

local DIRECTIONS = {
  { "7", "northwest" }, { "8", "north" }, { "9", "northeast" },
  { "4", "west" }, { "6", "east" },
  { "1", "southwest" }, { "2", "south" }, { "3", "southeast" },
}

local LIST = {}

local function add(binding) LIST[#LIST + 1] = binding end

for _, d in ipairs(DIRECTIONS) do
  add({ setting = "numpad_movement", key = "Numpad " .. d[1], command = d[2] })
end
add({ setting = "numpad_movement", key = "NumpadSubtract", command = "down" })
add({ setting = "numpad_movement", key = "NumpadAdd", command = "up" })

for _, d in ipairs(DIRECTIONS) do
  add({ setting = "numpad_scanning", key = "Ctrl+Numpad " .. d[1], command = "scan " .. d[2] })
end
add({ setting = "numpad_scanning", key = "Ctrl+NumpadSubtract", command = "scan down" })
add({ setting = "numpad_scanning", key = "Ctrl+NumpadAdd", command = "scan up" })
add({ setting = "numpad_scanning", key = "Ctrl+Numpad 5", command = "l" })

for tab = 1, 10 do
  add({ setting = "chat_tab_keys", key = "Alt+" .. (tab % 10), tab = tab })
end

return { list = LIST }
