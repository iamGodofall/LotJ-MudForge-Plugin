-- Holomap use case (HOLOMAP, src/application/holomap.lua) on a fake map port.
local rules = dofile("src/domain/holomap.lua")
local application = dofile("src/application/holomap.lua")

local STARTER = { rooms = {
  { num = 10, name = "Port", zone = "Ring", x = 0, y = 0, z = 0, exits = { e = 11 } },
  { num = 11, name = "Bank", zone = "Ring", x = 1, y = 0, z = 0, exits = { w = 10, u = 12 } },
  { num = 12, name = "Lift", zone = "Ring", x = 1, y = 0, z = 1, exits = { d = 11 } },
} }

local function make(options)
  options = options or {}
  local map = { rooms = {}, symbols = {}, imports = {}, player = options.player }
  local views, walks, reports = {}, {}, {}
  map.port = {
    exists = function(v) return map.rooms[v] ~= nil end,
    room = function(v) return map.rooms[v] end,
    areaRooms = function(area)
      local list = {}
      for num, room in pairs(map.rooms) do
        if room.area == area then list[#list + 1] = num end
      end
      table.sort(list)
      return list
    end,
    symbol = function(v) return map.symbols[v] end,
    player = function() return map.player end,
    import = function(data, done) map.imports[#map.imports + 1] = data; map.done = done end,
  }
  local app = application.new({
    rules = rules, starter = STARTER, map = map.port,
    publish = function(view) views[#views + 1] = view end,
    walk = function(v) walks[#walks + 1] = v; return options.walk ~= false end,
    report = function(text) reports[#reports + 1] = text end,
  })
  return app, map, views, walks, reports
end

local function load(map)
  for _, room in ipairs(STARTER.rooms) do
    map.rooms[room.num] = { num = room.num, name = room.name, area = room.zone,
      x = room.x, y = room.y, z = room.z, exits = room.exits }
  end
end

do -- map ready: the starter map merges once, then the view refreshes
  local app, map, views, _, reports = make()
  app.mapReady()
  assert(#map.imports == 1 and #map.imports[1].rooms == 3, "an empty map gets the starter rooms")
  load(map)
  map.done({ success = true, roomsAdded = 3 })
  assert(reports[1] == "starter map: 3 rooms added")
  map.done({ success = false, error = "bad json" })
  assert(reports[2] == "starter map not imported: bad json")
  map.done(nil)
  assert(#reports == 2, "a missing result says nothing")
  app.mapReady()
  assert(#map.imports == 1, "the map has the rooms now: no second import")
  assert(#views >= 1)
  print("PASS: the starter map is merged only while the map lacks it")
end

do -- Room.Info moves the cursor, follows the floor and keeps a trail
  local app, map, views = make()
  load(map)
  map.symbols[11] = "B"
  assert(app.roomInfo(nil) == false)
  assert(app.roomInfo(10) == true)
  local view = views[#views]
  assert(view.area == "Ring" and view.floor == 0 and view.current == 10 and #view.nodes == 3, "every floor, stacked")
  app.roomInfo(11)
  view = views[#views]
  assert(#view.trail == 1 and view.nodes[2].symbol == "B")
  assert(app.roomInfo(11) == false, "the same room again: no new step")
  app.roomInfo(12)
  view = views[#views]
  assert(view.floor == 1 and #view.nodes == 3 and #view.floors == 2, "the view follows the player upstairs")
  assert(app.floor(0) == true and views[#views].floor == 0, "a floor can be picked")
  assert(app.floor(7) == false and app.floor("x") == false, "only floors of this area")
  assert(app.floor("1") == true and views[#views].floor == 1)
  print("PASS: Room.Info, the floor selector and the trail")
end

do -- unknown rooms, the player's room at load, snapshots
  local app, map, views = make({ player = 11 })
  assert(app.snapshot().area == nil and #app.snapshot().nodes == 0, "no map data yet")
  assert(app.roomInfo(99) == true, "a room off the map still counts as a step")
  assert(views[#views].area == nil and views[#views].current == 99)
  load(map)
  local app2, map2, views2 = make({ player = 11 })
  load(map2)
  app2.mapReady()
  assert(#map2.imports == 0 and views2[#views2].current == 11, "the mapper's player room is the start")
  local app3, map3, views3 = make({ player = 11 })
  load(map3)
  app3.roomInfo(10)
  app3.mapReady()
  assert(views3[#views3].current == 10, "a Room.Info already seen wins over the stored room")
  app.mapUpdated()
  assert(views[#views].area == nil, "still off the map")
  app.roomInfo(10)
  assert(views[#views].area == "Ring")
  app.mapUpdated()
  assert(views[#views].area == "Ring" and app.snapshot().current == 10)
  print("PASS: off-map rooms, the stored player room and map updates")
end

do -- a click walks through the ground mapper and reports a refusal
  local app, map, _, walks, reports = make()
  load(map)
  app.roomInfo(10)
  assert(app.click(11) == true and walks[1] == 11)
  assert(app.click("11") == true and walks[2] == 11)
  assert(app.click("x") == false and app.click(10) == false, "no walk to nowhere or to here")
  local refusing, map2, _, _, reports2 = make({ walk = false })
  load(map2)
  assert(refusing.click(11) == false and reports2[1] == "click walk is off: lotj-set map_click_walk on")
  assert(#reports == 0)
  print("PASS: a click walks there through the ground mapper")
end
