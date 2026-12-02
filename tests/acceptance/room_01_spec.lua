-- ROOM-01 acceptance: a fixed room panel shows the Room.Info name and exits as
-- buttons plus the description lines, which leave the terminal while it is open.
local fake_host = dofile("tests/support/fake_host.lua")

-- The old base widgets, with the fixed deck switched off (lotj-set deck off).
local host = fake_host.new({ tables = { ["lotj-settings"] = { deck = false } } })
host.loadPlugin()
local panel = assert(host.widgets["lotj-room-panel"], "room panel widget")
assert(panel.visible == true, "the room panel is fixed: open from the start")
assert(panel.config.transparent == true, "a UI kit console window")
assert(host.commands["lotj-room"], "an open command")

host.gmcp("Room.Info", { vnum = 7, name = "Docking Bay 7", exits = { "north", "up" }, planet = "Tatooine" })
assert(host.line("Docking Bay 7") == false, "the name line is the card's title: it leaves the terminal")
assert(host.line("Sand drifts across the duracrete.") == false, "description removed from the terminal")
assert(host.line("Exits: north up.") == false, "the exits are on the card")
local room = host.last("lotj-room-panel", "room").room
assert(room.name == "Docking Bay 7" and room.description[1] == "Sand drifts across the duracrete.")
assert(room.exits[1].dir == "north" and room.exits[2].dir == "up")

host.post("lotj-room-panel", "move", { dir = "north" })
host.post("lotj-room-panel", "move", { dir = "quit" })
assert(#host.sends == 1 and host.sends[1] == "north", "an exit button sends its direction only")
host.post("lotj-room-panel", "ready", {})
assert(host.last("lotj-room-panel", "room").room.name == "Docking Bay 7", "a reloaded page gets the room")

host.commands["lotj-set"]("room_panel_gag off")
host.line("Docking Bay 7")
assert(host.line("Sand drifts across the duracrete.") == nil, "the setting keeps it in the terminal")
host.commands["lotj-set"]("room_panel_gag on")
host.widgets["lotj-room-panel"].visible = false
host.line("Docking Bay 7")
assert(host.line("Sand drifts across the duracrete.") == nil, "a closed panel never hides text")
host.commands["lotj-room"]()
assert(host.widgets["lotj-room-panel"].visible == true)
print("PASS: ROOM-01 room panel with name, description and exit buttons; description gagged")

local offline = fake_host.new({ failWidget = { ["lotj-room-panel"] = true } })
offline.loadPlugin()
offline.gmcp("Room.Info", { vnum = 1, name = "X" })
assert(offline.line("X") == nil and offline.line("Text.") == nil, "no panel, no gag")
print("PASS: without the widget nothing is gagged")
