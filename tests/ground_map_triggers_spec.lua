-- Ground map adapter (ROOM-03, src/widgets/lotj-ground-map.lua) through the
-- fake host: the single Room.Info listener, the Mapper API port, numeric ids
-- only (regression for the string vs number bug), click to walk, and resize
-- and readiness guards.
local fake_host = dofile("tests/support/fake_host.lua")

do -- through the real plugin: Room.Info automaps, the cursor follows, clicks walk
  local host = fake_host.new()
  host.loadPlugin()
  local triggers = #host.triggers
  host.mapReady()
  host.gmcp("Room.Info", { vnum = "4210", name = "Docking Bay 7", planet = "Tatooine", exits = { north = "O" } })
  assert(host.map.rooms[4210] and host.map.rooms[4210].name == "Docking Bay 7", "string vnum maps room 4210")
  assert(host.map.rooms["4210"] == nil, "never a string key")
  assert(host.playerRoom == 4210 and type(host.playerRoom) == "number", "cursor on the numeric id")
  assert(host.map.stubs[4210][1] == "n")
  host.env.onSend("s1", "north")
  host.gmcp("Room.Info", { vnum = 4211, name = "Street", planet = "Tatooine", exits = { south = "O" } })
  assert(host.map.rooms[4211].y == -1 and host.map.exits["4210n"] == 4211 and host.map.exits["4211s"] == 4210)
  host.line("You enter a Lambda-class shuttle 'Red Fury'.")
  host.line("Docking Bay 7")
  assert(host.playerRoom == 4211, "text lines never move the cursor")
  host.line("Street [Bank]")
  local symbol
  for _, call in ipairs(host.calls) do if call[1] == "setRoomSymbol" then symbol = call end end
  assert(symbol and symbol[2] == 4211 and symbol[3] == "B" and symbol[4] == "#CC79A7", "upstream amenity symbol")
  host.mapRoomClick("4210")
  assert(host.map.walks[1].vnum == 4210, "click walks to the numeric room")
  host.map.walks[1].done({ success = false, error = "no path" })
  local reported
  for _, call in ipairs(host.calls) do
    if call[1] == "print" and tostring(call[2]):find("no path to room 4210", 1, true) then reported = true end
  end
  assert(reported, "a failed walk says why")
  assert(#host.triggers == triggers, "no text triggers for room names")
  host.commands["lotj-set"]("map_click_walk off")
  host.mapRoomClick(4210)
  assert(#host.map.walks == 1)
  print("PASS: Room.Info automaps numeric rooms; clicks walk; names never move the cursor")
end

do -- before the map is ready nothing is written; explicit ids only
  local host = fake_host.new()
  local map = host.env.loadModule("src/widgets/lotj-ground-map.lua")
  local seen = {}
  map.init(function() end, function(data) seen[#seen + 1] = data end, {
    roomInfo = function() end, click = function() end,
  })
  host.gmcp("Room.Info", { vnum = 5 })
  assert(#seen == 1 and next(host.map.rooms) == nil, "other consumers still get the packet")
  assert(map.port.exists(5) == false and map.port.room(5) == nil and #map.port.stubs(5) == 0)
  assert(not map.port.add(5, {}) and not map.port.stub(5, "n") and not map.port.door(5, "n"))
  assert(not map.port.exit(5, "n", 6) and not map.port.symbol(5, "B"))
  map.port.here(5)
  map.port.walk(5, function() end)
  assert(host.playerRoom == nil and #host.map.walks == 0)
  assert(map.updateMapForRoom("Docking Bay") == false, "a name is never a room id")
  host.mapReady()
  assert(map.updateMapForRoom(5) == false, "unknown room")
  host.map.rooms[5] = { name = "", area = "", x = 0, y = 0, z = 0 }
  assert(map.updateMapForRoom(5) == true and host.playerRoom == 5)
  host.room = { id = 5 }
  host.playerRoom = nil
  map.port.here(5)
  assert(host.playerRoom == nil, "already there: no cursor write")
  local emits = host.count("emit")
  map.handleMapClick(5)
  assert(host.count("emit") == emits + 1, "an unnamed room is announced by its number")
  map.handleMapClick("junk")
  assert(host.count("emit") == emits + 1)
  print("PASS: writes wait for the map; only numeric ids move the cursor")
end

do -- resize waits for readiness; an old readiness callback cannot unlock a new map
  local host = fake_host.new()
  local resizes, resize = 0, nil
  host.env.on = function(event, callback) if event == "windowResize" then resize = callback end end
  host.env.moveWidget = function(id, x, y) assert(x == 20 and y == 20) end
  host.env.resizeWidget = function(id, w, h) assert(w == 400 and h == 400) resizes = resizes + 1 end
  local map = host.env.loadModule("src/widgets/lotj-ground-map.lua")
  map.init()
  resize()
  assert(resizes == 0, "resize before map readiness is ignored")
  local stale = host.mapReady
  map.cleanup()
  map.init()
  stale()
  resize()
  assert(resizes == 0, "an old readiness callback does not enable the replacement map")
  host.mapReady()
  resize()
  assert(resizes == 1)
  map.init() -- already created: no second widget
  map.cleanup()
  map.cleanup()
  print("PASS: only the current map's callbacks can resize the widget")
end
