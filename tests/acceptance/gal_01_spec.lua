-- GAL-01 acceptance: Ship.System moves the map position, and the player's
-- own markers (`gmap`, as the upstream aliases) can be added, edited and
-- removed and survive a reload, without sending anything to the game.
-- Still to check in MudForge: Ship.System in flight and a newer public catalogue.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
local NAV = "lotj-scrapper-cockpit"
host.post(NAV, "ready", {})
host.gmcp("Ship.System", { x = 23, y = 3 })
assert(host.last(NAV, "galaxy").location.x == 23)
host.gmcp("Ship.System", { x = 0, y = 0 })
assert(host.last(NAV, "galaxy").location.x == 0, "a system change moves the position")

local gmap = assert(host.commands.gmap, "gmap command")
gmap('add "Hidden Base" -50 75')
gmap('add "Hidden Base" -40 70')
local map = host.last(NAV, "galaxy").systems
local marker = map[#map]
assert(marker.name == "Hidden Base" and marker.x == -40 and marker.manual, "editing moves the marker")
assert(host.tables["lotj-galaxy-markers"][1].x == -40, "saved per world")
gmap("list")
assert(#host.sends == 0, "markers never reach the game")

-- A reload reads the saved markers back.
local again = fake_host.new({ tables = host.tables })
again.loadPlugin()
again.post(NAV, "ready", {})
local reloaded = again.last(NAV, "galaxy").systems
assert(reloaded[#reloaded].name == "Hidden Base")
again.events[NAV].menuselect({ id = "delete:Hidden Base" })
local after = again.last(NAV, "galaxy").systems
assert(after[#after].name ~= "Hidden Base" and #again.tables["lotj-galaxy-markers"] == 0 and #again.sends == 0,
  "Delete marker removes it without a command")
print("PASS: GAL-01 position follows Ship.System; gmap markers edit, persist and delete locally")
