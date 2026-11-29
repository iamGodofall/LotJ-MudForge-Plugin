-- Galaxy map use case (src/application/galaxy-map.lua, GAL-02/03).
local rules = dofile("src/domain/galaxy-systems.lua")
local Galaxy = dofile("src/application/galaxy-map.lua")
local markerRules = dofile("src/domain/galaxy-markers.lua")

local systems, planets, sent = {}, {}, {}
local online = true
local stored, saves, saveResult = { { name = "Old Base", x = 9, y = 9 } }, {}, true
local app = Galaxy.new({
  markers = markerRules,
  load = function() return stored end,
  save = function(list) saves[#saves + 1] = list; return saveResult end,
  rules = rules,
  public = { { name = "Corusca Sector", label = "Coruscant", x = 0, y = 0, planets = "Coruscant" } },
  publishSystems = function(list) systems[#systems + 1] = list end,
  publishPlanet = function(name) planets[#planets + 1] = name or false end,
  send = function(command) sent[#sent + 1] = command; return online end,
})

-- Before Galaxy.Systems: the public catalogue, so the tab is never empty.
assert(app.systems()[1].name == "Corusca Sector" and app.systems()[2].name == "Old Base" and #systems == 0,
  "saved markers load with the map")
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

-- GAL-01: gmap markers join the map, are saved, and never reach the game.
local before = #sent
local lines = app.gmap('add "Hidden Base" -50 75')
assert(lines[1]:find("adicionado") and #saves == 1 and #saves[1] == 2)
local drawn = systems[#systems]
assert(drawn[1].name == "Kuat Sector" and drawn[2].name == "Hidden Base" and drawn[2].manual and drawn[3].name == "Old Base")
assert(#app.gmap("list") == 2 and #saves == 1, "list changes nothing")
assert(app.choose("delete:Old Base") == true and #saves == 2 and #saves[2] == 1, "Delete marker in the menu")
assert(app.choose("delete:Kuat Sector") == false, "a game system cannot be deleted")
assert(app.choose("delete:Old Base") == false, "already gone")
online = true
assert(app.choose("calc:Hidden Base") == true and sent[#sent] == "calculate '-50 75'", "route to a marker")
assert(#sent == before + 1, "only the route was sent")
saveResult = false
lines = app.gmap("clear")
assert(lines[1] == "1 marcador removido" and lines[2]:find("^não salvo"), "a failed save is reported")
assert(#app.systems() == 1)

print("PASS: galaxy map follows Galaxy.Systems and Room.Info and sends menu commands")
