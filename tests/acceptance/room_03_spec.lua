-- ROOM-03 acceptance: ground mapper parity with upstream lotj-mudlet-ui
-- mapper.lua — Room.Info automapper, amenities, click speedwalk — and a
-- regression for the string vs number room id bug.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
host.mapReady()

-- Automapper: rooms, stubs, doors and links from Room.Info and the sent move.
host.gmcp("Room.Info", { vnum = "100", name = "Landing Pad", planet = "Tatooine", exits = { north = "O", east = "C" } })
host.env.onSend("s1", "n")
host.gmcp("Room.Info", { vnum = "101", name = "Spaceport Road", planet = "Tatooine", exits = { south = "O" } })
local pad, road = host.map.rooms[100], host.map.rooms[101]
assert(pad and road and pad.area == "Tatooine" and road.x == pad.x and road.y == pad.y - 1)
assert(host.map.exits["100n"] == 101 and host.map.exits["101s"] == 100 and host.map.doors["100e"] == 2)

-- String vs number: the cursor, the map and the click all use numbers.
assert(host.playerRoom == 101 and host.map.rooms["101"] == nil)
host.line("You enter Spaceport Road.")
assert(host.playerRoom == 101, "a text line with a room name never moves the cursor")

-- Amenities: the upstream symbol on the current room.
host.line("Spaceport Road [Hotel]")
local marked
for _, call in ipairs(host.calls) do
  if call[1] == "setRoomSymbol" and call[2] == 101 and call[3] == "H" then marked = true end
end
assert(marked, "Hotel → H like upstream amenityEnvCodes")

-- Click speedwalk.
host.mapRoomClick(100)
assert(host.map.walks[1] and host.map.walks[1].vnum == 100)
print("PASS: ROOM-03 automapper, amenities, click speedwalk and numeric room ids")
