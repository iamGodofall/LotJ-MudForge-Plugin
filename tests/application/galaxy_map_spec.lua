-- Galaxy map use case (src/application/galaxy-map.lua, GAL-02/03).
local rules = dofile("src/domain/galaxy-systems.lua")
local Galaxy = dofile("src/application/galaxy-map.lua")

local systems, planets, sent = {}, {}, {}
local online = true
local app = Galaxy.new({
  rules = rules,
  public = { { name = "Corusca Sector", label = "Coruscant", x = 0, y = 0, planets = "Coruscant" } },
  publishSystems = function(list) systems[#systems + 1] = list end,
  publishPlanet = function(name) planets[#planets + 1] = name or false end,
  send = function(command) sent[#sent + 1] = command; return online end,
})

-- Before Galaxy.Systems: the public catalogue, so the tab is never empty.
assert(app.systems()[1].name == "Corusca Sector" and #systems == 0)
assert(app.choose("calc:Corusca Sector") == true and sent[1] == "calculate '0 0'")

-- GAL-02: a Galaxy.Systems packet replaces the catalogue and redraws.
assert(app.observe({ ["Kuat Sector"] = { x = 5, y = -5, Kuat = { government = "The Empire" } } }) == true)
assert(#systems == 1 and systems[1][1].name == "Kuat Sector" and systems[1][1].color == "#56B4E9")
assert(app.choose("calc:Corusca Sector") == false, "a system no longer on the map sends nothing")
assert(#sent == 1)

-- GAL-03: menu choices send their command; unknown ids send nothing.
assert(app.choose("res:Kuat") == true and sent[2] == 'showplanet "Kuat" resources')
assert(app.choose("nope") == false and app.choose(nil) == false and #sent == 2)
online = false
assert(app.choose("ai:Kuat") == false and sent[3] == 'showplanet "Kuat" ai', "a failed send is reported")

-- An empty or malformed packet keeps the last map.
assert(app.observe({}) == false and app.observe("x") == false and #systems == 1)

-- Room.Info.planet marks the planet the player is on; repeats do not redraw.
assert(app.observeRoom({ planet = "Kuat" }) == true and planets[1] == "Kuat")
assert(app.observeRoom({ planet = "Kuat", name = "Dock" }) == false and #planets == 1)
assert(app.planet() == "Kuat")
assert(app.observeRoom({ name = "Space" }) == true and planets[2] == false, "leaving the planet clears it")
assert(app.observeRoom(nil) == false and #planets == 2)

print("PASS: galaxy map follows Galaxy.Systems and Room.Info and sends menu commands")
