-- GAL-02 acceptance: the Galaxy tab draws Galaxy.Systems by government, marks
-- the Ship.System position and the Room.Info planet (upstream galaxy-map.lua).
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
local NAV = "lotj-scrapper-cockpit"
host.post(NAV, "ready", {})
assert(#host.last(NAV, "galaxy").systems == 15, "public catalogue until Galaxy.Systems arrives")
host.gmcp("Galaxy.Systems", {
  ["Kuat Sector"] = { x = 5, y = -5, Kuat = { government = "The Empire" } },
  ["Corusca Sector"] = { x = 0, y = 0, Coruscant = { government = "The New Republic" } },
})
local map = host.last(NAV, "galaxy")
assert(#map.systems == 2 and map.systems[1].color ~= map.systems[2].color, "one colour per government")
host.gmcp("Ship.System", { x = 5, y = -5 })
assert(host.last(NAV, "galaxy").location.x == 5)
host.gmcp("Room.Info", { planet = "Coruscant" })
assert(host.last(NAV, "galaxy").planet == "Coruscant")
print("PASS: GAL-02 galaxy map from Galaxy.Systems, Ship.System and Room.Info.planet")
