-- ROOM-04 acceptance: ship, follow, taxi, dark room and invalid moves become
-- room panel state plus a visual effect, and the plugin prints no line.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
local function prints() return host.count("print") end
local before = prints()
local function room() return host.last("lotj-room-panel", "room").room end

host.gmcp("Room.Info", { vnum = 1, name = "Landing Pad", planet = "Tatooine" })
assert(host.line("You enter a Lambda-class shuttle 'Red Fury'.") == nil)
assert(room().status.ship == "Red Fury")
host.gmcp("Room.Info", { vnum = 2, name = "Shuttle Cockpit" })
assert(room().status.aboard == true, "no planet in Room.Info: aboard a ship")
host.line("You exit the ship.")
assert(room().status.ship == nil)
host.line("You now follow Kyle Katarn.")
assert(room().status.following == "Kyle Katarn")
host.line("A taxi picks you up and drives you to a safe location.")
host.gmcp("Room.Info", { vnum = 3, name = "Plaza", planet = "Coruscant" })
assert(room().status.taxi == true)
host.line("It is pitch black ... ")
assert(room().status.dark == true)
assert(host.line("Alas, you cannot go that way.") == nil, "the game line stays as it is")
assert(room().effect.kind == "invalidMove" and room().effect.seq == 1)
assert(prints() == before, "no extra terminal line")
assert(host.widgets["lotj-room-panel"].properties.content:find("lotj-bump", 1, true), "visual effect")
print("PASS: ROOM-04 ship, follow, taxi, dark room and invalid move shown in the room panel")
