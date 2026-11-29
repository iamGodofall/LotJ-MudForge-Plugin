-- Ground automapper use case (ROOM-03, src/application/ground-mapper.lua) on a fake map port.
local rules = dofile("src/domain/ground-mapper.lua")
local classify = dofile("src/domain/game-line.lua").new({}).classify
local application = dofile("src/application/ground-mapper.lua")

local function fakeMap()
  local map = { rooms = {}, stubs = {}, doors = {}, exits = {}, symbols = {}, here = nil, walks = {} }
  map.port = {
    exists = function(v) return map.rooms[v] ~= nil end,
    room = function(v) return map.rooms[v] end,
    stubs = function(v) return map.stubs[v] or {} end,
    add = function(v, fields) map.rooms[v] = fields; return true end,
    stub = function(v, d) map.stubs[v] = map.stubs[v] or {}; table.insert(map.stubs[v], d) end,
    door = function(v, d) map.doors[v .. d] = true end,
    exit = function(from, d, to) map.exits[from .. d] = to end,
    here = function(v) map.here = v end,
    symbol = function(v, s) map.symbols[v] = s end,
    walk = function(v, done) map.walks[#map.walks + 1] = v; map.done = done end,
  }
  return map
end

local function make(settings)
  local map, reports = fakeMap(), {}
  local app = application.new({
    rules = rules, classify = classify, map = map.port,
    setting = function(key) return settings[key] ~= false end,
    report = function(text) reports[#reports + 1] = text end,
  })
  return app, map, reports
end

do -- Room.Info automaps, places by the sent move and links both ways
  local app, map = make({})
  assert(app.roomInfo({ name = "Pad", planet = "Tatooine", exits = { north = "O", east = "C" } }) == nil,
    "no vnum yet: wait for it")
  assert(app.roomInfo({ vnum = "100" }) == 100, "string vnum becomes 100")
  assert(map.rooms[100].name == "Pad" and map.rooms[100].area == "Tatooine" and map.here == 100)
  assert(map.doors["100e"] and #map.stubs[100] == 2)
  assert(app.sent("north") and not app.sent("say hello"))
  app.roomInfo({ vnum = 101, name = "Street", planet = "Tatooine", exits = { south = "O" } })
  assert(map.rooms[101].y == -1 and map.exits["100n"] == 101 and map.exits["101s"] == 100 and map.here == 101)
  assert(app.roomInfo({ vnum = 101 }) == 101 and app.current() == 101, "same room again: nothing new")
  print("PASS: Room.Info automaps, places and links rooms")
end

do -- invalid moves pop the queue; known rooms are not rewritten; ships name the area
  local app, map = make({})
  app.roomInfo({ vnum = 1, name = "A", planet = "P", exits = { "north" } })
  app.sent("n")
  app.sent("e")
  assert(app.readLine("Alas, you cannot go that way.") == true, "upstream popMoveDir")
  app.roomInfo({ vnum = 2, name = "B", planet = "P", exits = { "west" } })
  assert(map.rooms[2].x == 1 and map.exits["1e"] == 2, "the move that worked is east")
  map.rooms[3] = { x = 9, y = 9, z = 0, area = "P", name = "Known" }
  app.sent("s")
  app.roomInfo({ vnum = 3, name = "Known", planet = "P", exits = {} })
  assert(map.rooms[3].x == 9 and map.exits["2s"] == 3, "a known room keeps its place; the exit is linked")
  assert(app.readLine("You enter a Lambda-class shuttle 'Red Fury'.") == true)
  app.roomInfo({ vnum = 50, name = "Cockpit" })
  assert(map.rooms[50].area == "Red Fury", "a new room without planet: aboard, the ship's name")
  app.roomInfo({ exits = { "aft" } })
  app.roomInfo({ name = "Cockpit", vnum = 50 })
  assert(app.current() == 50, "a partial packet for the same room merges")
  assert(app.readLine("You exit the ship.") == true and app.readLine("A tall tree.") == false)
  assert(app.readLine("You now follow Kyle.") == false, "other room events are not the mapper's")
  print("PASS: invalid moves, known rooms and ship areas follow upstream")
end

do -- amenity lines put the upstream symbol on the current room
  local app, map = make({})
  assert(app.readLine("Coruscant Bank [Bank]") == false, "no room yet")
  app.roomInfo({ vnum = 7, name = "Coruscant Bank", planet = "Coruscant" })
  assert(app.readLine("Coruscant Bank [Bank]") == true and map.symbols[7] == "B")
  assert(app.readLine("Other Place [Bank]") == false, "upstream room-name check")
  print("PASS: amenities mark the mapped room")
end

do -- click to walk, and the settings
  local app, map, reports = make({})
  app.roomInfo({ vnum = 1, name = "A", planet = "P" })
  assert(app.click("1") == false, "already there")
  assert(app.click("4210") == true and map.walks[1] == 4210, "string id from the click becomes a number")
  map.done({ success = false, error = "no path" })
  assert(reports[1] == "no path to room 4210: no path")
  map.done({ success = true })
  assert(#reports == 1 and app.click("x") == false)
  local off, offMap = make({ automap = false, map_click_walk = false })
  off.roomInfo({ vnum = 9, name = "Z" })
  assert(offMap.rooms[9] == nil and offMap.here == nil, "automap off writes nothing")
  offMap.rooms[9] = { x = 0, y = 0, z = 0, area = "" }
  off.roomInfo({ vnum = 9 })
  assert(offMap.here == nil, "same room id")
  off.roomInfo({ vnum = 10 })
  assert(off.click(9) == false and #offMap.walks == 0)
  assert(off.roomInfo("junk") == nil and off.roomInfo({ vnum = "Docking Bay" }) == nil)
  print("PASS: click walks to the room; automap and click walk can be turned off")
end
