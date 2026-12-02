-- Holomap rules (HOLOMAP, src/domain/holomap.lua): starter import decision,
-- isometric projection, floor view and the step trail.
local holomap = dofile("src/domain/holomap.lua")
local starter = dofile("src/domain/starter-map.lua")
local AMENITIES = dofile("src/domain/game-line.lua").AMENITIES

do -- the starter map is imported only while the map lacks its rooms
  local all = function() return true end
  assert(holomap.importData(starter.rooms, all) == nil, "every room there: nothing to import")
  local missing = function(vnum) return vnum ~= 404 end
  local data = holomap.importData(starter.rooms, missing)
  assert(data and #data.rooms == #starter.rooms, "one missing room: send the whole starter map to merge")
  local first = data.rooms[1]
  assert(first.num == 403 and first.zone == "Ring of Kafrene" and first.exits.s == 449)
  first.name = "changed"
  assert(starter.rooms[1].name ~= "changed", "the import gets a copy, not the module's tables")
  assert(holomap.importData({}, missing) == nil and holomap.importData(nil, missing) == nil)
  print("PASS: the starter map is imported only when the map lacks its rooms")
end

do -- isometric projection: east goes right-down, north goes right-up
  local x0, y0 = holomap.project(0, 0)
  local xe, ye = holomap.project(1, 0)
  local xn, yn = holomap.project(0, -1)
  assert(x0 == 0 and y0 == 0)
  assert(xe > 0 and ye > 0, "east: right and down the screen")
  assert(xn > 0 and yn < 0, "north (y - 1 in MudForge): right and up")
  print("PASS: rooms are projected isometrically")
end

local function room(num, x, y, z, exits, extra)
  local r = { num = num, name = "Room " .. num, x = x, y = y, z = z, exits = exits or {} }
  for k, v in pairs(extra or {}) do r[k] = v end
  return r
end

do -- every floor stacked in 3D, the shown one bright; links once per pair, floors listed
  local rooms = {
    room(1, 0, 0, 0, { e = 2, n = 3, u = 4 }, { symbol = "H" }),
    room(2, 1, 0, 0, { w = 1, ["enter portal"] = 9 }),
    room(3, 0, -1, 0, { southeast = 2 }), -- one-way: 1 → 3 draws; long names too
    room(4, 0, 0, 1, { down = 1 }),
    room(5, 5, 5, -1, {}),
  }
  local view = holomap.view(rooms, { floor = 0, current = 1, area = "Kafrene" })
  assert(view.area == "Kafrene" and view.floor == 0 and view.current == 1)
  assert(#view.floors == 3 and view.floors[1] == 1 and view.floors[2] == 0 and view.floors[3] == -1,
    "floors top to bottom")
  assert(#view.nodes == 5, "every floor in one view")
  local byNum = {}
  for _, node in ipairs(view.nodes) do byNum[node.num] = node end
  assert(byNum[1].symbol == "H" and byNum[1].color == "#D55E00" and byNum[1].up == true and byNum[1].down == nil)
  assert(byNum[2].symbol == nil and byNum[2].color == nil and byNum[1].name == "Room 1")
  assert(not byNum[1].far and byNum[4].far and byNum[5].far and byNum[4].z == 1, "other floors are far")
  assert(byNum[4].sy < byNum[1].sy - holomap.LEVEL / 2, "the floor above is drawn higher")
  assert(#view.links == 4, "1-2 once, 1-3 one-way, 3-2, and 1 up to 4; portal and missing rooms not drawn")
  local verticals = 0
  for _, link in ipairs(view.links) do if link.vertical then verticals = verticals + 1; assert(link.far) end end
  assert(verticals == 1, "up/down exits are vertical links")
  for _, node in ipairs(view.nodes) do
    assert(node.sx >= holomap.PAD and node.sy >= holomap.PAD, "translated into the view box")
    assert(node.sx <= view.width - holomap.PAD and node.sy <= view.height - holomap.PAD)
  end
  -- Each floor stands on its own deck plate, lifted with it and inside the view.
  assert(#view.plates == 3 and view.plates[1].z == 1 and view.plates[1].far and not view.plates[2].far)
  assert(view.plates[1].label == "DECK +1" and view.plates[2].label == "DECK 0" and view.plates[3].label == "DECK -1")
  local function lowest(plate) local y = -math.huge; for _, p in ipairs(plate.points) do y = math.max(y, p[2]) end; return y end
  assert(lowest(view.plates[1]) < lowest(view.plates[2]) - holomap.LEVEL / 2, "the plate above sits higher")
  assert(view.level == holomap.LEVEL, "a small area keeps the base rise")
  local wide = {}
  for i = 0, 19 do wide[#wide + 1] = room(100 + i, i, 0, 0, {}) end
  wide[#wide + 1] = room(200, 0, 0, 1, {})
  local tall = holomap.view(wide, { floor = 0 })
  assert(tall.level > holomap.LEVEL, "a big floor raises the next one higher, clear of it")
  for _, plate in ipairs(view.plates) do
    assert(#plate.points == 4)
    for _, p in ipairs(plate.points) do assert(p[1] >= holomap.PAD - 0.001 and p[2] >= holomap.PAD - 0.001 and p[1] <= view.width and p[2] <= view.height) end
  end
  local upper = holomap.view(rooms, { floor = 1, current = 1 })
  local top
  for _, node in ipairs(upper.nodes) do if node.num == 4 then top = node end end
  assert(#upper.nodes == 5 and top.down == true and not top.far, "floor 1 shown: its rooms are bright")
  print("PASS: a floor view lists its rooms, links and the floors")
end

do -- empty and unknown input
  local view = holomap.view(nil, {})
  assert(#view.nodes == 0 and #view.links == 0 and #view.floors == 0 and #view.trail == 0)
  assert(view.width == holomap.PAD * 2 and view.height == holomap.PAD * 2)
  local bad = holomap.view({ { num = 1, name = "no coords" }, room(2, 0, 0, 0, { n = "x" }) }, { floor = 0 })
  assert(#bad.nodes == 1 and #bad.links == 0, "rooms without coordinates and odd exits are skipped")
  print("PASS: empty and malformed rooms give an empty view")
end

do -- the trail keeps the last 3 steps, oldest first, and fades
  local trail = {}
  trail = holomap.pushTrail(trail, 1)
  trail = holomap.pushTrail(trail, 1)
  assert(#trail == 1, "same room twice is one step")
  for _, v in ipairs({ 2, 3, 4, 5 }) do trail = holomap.pushTrail(trail, v) end
  assert(#trail == 4 and trail[1] == 2 and trail[4] == 5, "current room plus the 3 before it")
  assert(#holomap.pushTrail(trail, nil) == 4)
  local rooms = { room(2, 0, 0, 0), room(3, 1, 0, 0), room(4, 2, 0, 0), room(5, 3, 0, 1) }
  local view = holomap.view(rooms, { floor = 0, trail = trail })
  assert(#view.trail == 3, "2→3, 3→4 and the step up to floor 1: every floor is drawn")
  assert(view.trail[1].age == 3 and view.trail[2].age == 2 and view.trail[1].x1 and view.trail[1].y2,
    "age 1 is the newest step")
  print("PASS: a 3-step trail, oldest first, across floors")
end

do -- the legend matches the amenity symbols the mapper writes
  local symbols = {}
  for _, entry in ipairs(holomap.LEGEND) do
    assert(entry.symbol and entry.label and entry.color)
    symbols[entry.symbol] = true
  end
  for _, symbol in pairs(AMENITIES) do assert(symbols[symbol], symbol) end
  print("PASS: every amenity symbol has a legend entry")
end
