-- Holomap rules (HOLOMAP): the starter map import decision, the isometric
-- projection of one floor of an area, and the fading trail of the last steps.
-- Pure: plain tables in, plain tables out. Coordinates are MudForge's map
-- coordinates (y grows southward, guide §11.5).

local TILE_X, TILE_Y = 14, 8 -- half a room tile on screen, in view units
local PAD = 24               -- room around the drawing inside the view box
local TRAIL = 3              -- steps drawn behind the current room
local LEVEL = 64             -- screen rise between two floors (3D stack)

-- Amenity symbols the mapper writes (game-line AMENITIES, upstream
-- amenityEnvCodes), with the ground map's colours.
local LEGEND = {
  { symbol = "H", label = "Hotel", color = "#D55E00" },
  { symbol = "B", label = "Bacta / Bank / Broadcast", color = "#CC79A7" },
  { symbol = "L", label = "Library / Locker / Lift landing", color = "#94A3B8" },
  { symbol = "T", label = "Turbolift", color = "#E69F00" },
  { symbol = "W", label = "Workshop", color = "#009E73" },
  { symbol = "P", label = "Package", color = "#56B4E9" },
}

-- Compass exits drawn as lines; up and down mark the room instead.
-- Short and long names: the map keeps whichever the writer used.
local COLORS = {}
for _, entry in ipairs(LEGEND) do COLORS[entry.symbol] = entry.color end

local FLAT = { n = true, ne = true, nw = true, e = true, w = true, s = true, se = true, sw = true,
  north = true, northeast = true, northwest = true, east = true, west = true, south = true,
  southeast = true, southwest = true }

local function copy(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for key, item in pairs(value) do out[key] = copy(item) end
  return out
end

-- importData(rooms, exists): the map JSON table to merge, or nil when the
-- map already has every starter room (upstream mapper.lua loads
-- starter-map.dat only when the map has no areas).
local function importData(rooms, exists)
  if type(rooms) ~= "table" then return nil end
  for _, room in ipairs(rooms) do
    if not exists(room.num) then return { rooms = copy(rooms) } end
  end
  return nil
end

-- project(x, y): isometric screen position of a map cell.
local function project(x, y)
  return (x - y) * TILE_X, (x + y) * TILE_Y
end

local function placed(room)
  return type(room) == "table" and type(room.num) == "number" and type(room.x) == "number"
    and type(room.y) == "number" and type(room.z) == "number"
end

-- floors(rooms): the distinct z levels, top floor first.
local function floors(rooms)
  local seen, list = {}, {}
  for _, room in ipairs(rooms) do
    if not seen[room.z] then
      seen[room.z] = true
      list[#list + 1] = room.z
    end
  end
  table.sort(list, function(a, b) return a > b end)
  return list
end

-- pushTrail(trail, vnum): the current room appended, keeping it and the
-- TRAIL rooms before it.
local function pushTrail(trail, vnum)
  local out = {}
  for _, item in ipairs(trail or {}) do out[#out + 1] = item end
  if vnum == nil or out[#out] == vnum then return out end
  out[#out + 1] = vnum
  while #out > TRAIL + 1 do table.remove(out, 1) end
  return out
end

-- view(rooms, options): what the holomap draws: every floor of the area,
-- stacked in 3D (each floor LEVEL higher than the one below), the shown
-- floor bright and the others marked `far`; up/down exits as vertical links.
-- Each floor stands on its own deck plate (`plates`: { z, far, points,
-- label }, the floor's footprint as an isometric slab), so levels read as
-- levels and not as more rooms further north.
-- rooms: { num, name, x, y, z, exits = { dir = vnum }, symbol? } (getMapRoom shape).
-- options: area, floor, current (vnum), trail (vnums, oldest first).
-- Optional fields are set by assignment only: a nil inside a table
-- constructor reaches the page as null.
local function view(rooms, options)
  local all = {}
  for _, room in ipairs(rooms or {}) do
    if placed(room) then all[#all + 1] = room end
  end
  local out = { area = options.area, floor = options.floor, current = options.current,
    floors = floors(all), nodes = {}, links = {}, trail = {}, plates = {} }
  -- Each floor's grid footprint; the rise between floors grows with the
  -- deepest footprint, so on a big area the floors stack clear of each other.
  local box, rise = {}, LEVEL
  for _, room in ipairs(all) do
    local b = box[room.z]
    if not b then
      b = { x1 = room.x, x2 = room.x, y1 = room.y, y2 = room.y }
      box[room.z] = b
    end
    b.x1, b.x2 = math.min(b.x1, room.x), math.max(b.x2, room.x)
    b.y1, b.y2 = math.min(b.y1, room.y), math.max(b.y2, room.y)
  end
  for _, b in pairs(box) do
    rise = math.max(rise, ((b.x2 - b.x1) + (b.y2 - b.y1) + 1.2) * TILE_Y * 0.75)
  end
  out.level = rise
  local byNum, minX, minY, maxX, maxY = {}, math.huge, math.huge, -math.huge, -math.huge
  for _, room in ipairs(all) do
    do
      local sx, sy = project(room.x, room.y)
      sy = sy - (room.z - (options.floor or 0)) * rise
      local node = { num = room.num, name = room.name or "", sx = sx, sy = sy, z = room.z, gx = room.x, gy = room.y }
      if room.z ~= options.floor then node.far = true end
      if room.symbol and room.symbol ~= "" then
        node.symbol = room.symbol
        node.color = COLORS[room.symbol]
      end
      local exits = type(room.exits) == "table" and room.exits or {}
      if exits.u or exits.up then node.up = true end
      if exits.d or exits.down then node.down = true end
      node.exits = exits
      out.nodes[#out.nodes + 1] = node
      byNum[room.num] = node
      minX, minY = math.min(minX, sx), math.min(minY, sy)
      maxX, maxY = math.max(maxX, sx), math.max(maxY, sy)
    end
  end
  -- Deck plates: each floor's footprint, half a room wider, lifted with its floor.
  for _, z in ipairs(out.floors) do
    local b, lift = box[z], (z - (options.floor or 0)) * rise
    local points = {}
    for _, corner in ipairs({ { b.x1 - 0.6, b.y1 - 0.6 }, { b.x2 + 0.6, b.y1 - 0.6 },
      { b.x2 + 0.6, b.y2 + 0.6 }, { b.x1 - 0.6, b.y2 + 0.6 } }) do
      local px, py = project(corner[1], corner[2])
      py = py - lift + 4 -- under the boxes' feet
      points[#points + 1] = { px, py }
      minX, minY = math.min(minX, px), math.min(minY, py)
      maxX, maxY = math.max(maxX, px), math.max(maxY, py)
    end
    local plate = { z = z, points = points, label = "DECK " .. (z > 0 and "+" or "") .. z }
    if z ~= options.floor then plate.far = true end
    out.plates[#out.plates + 1] = plate
  end
  if #out.nodes == 0 then minX, minY, maxX, maxY = 0, 0, 0, 0 end
  for _, node in ipairs(out.nodes) do
    node.sx, node.sy = node.sx - minX + PAD, node.sy - minY + PAD
  end
  for _, plate in ipairs(out.plates) do
    for _, point in ipairs(plate.points) do point[1], point[2] = point[1] - minX + PAD, point[2] - minY + PAD end
  end
  out.width, out.height = maxX - minX + PAD * 2, maxY - minY + PAD * 2

  local linked = {}
  for _, node in ipairs(out.nodes) do
    for dir, target in pairs(node.exits) do
      local vertical = dir == "u" or dir == "up" or dir == "d" or dir == "down"
      local other = (FLAT[dir] or vertical) and byNum[target]
      if other and (vertical or other.z == node.z) then
        local key = math.min(node.num, other.num) .. ":" .. math.max(node.num, other.num)
        if not linked[key] then
          linked[key] = true
          local link = { from = node.num, to = other.num, x1 = node.sx, y1 = node.sy, x2 = other.sx, y2 = other.sy }
          if vertical then link.vertical = true end
          if node.far or other.far then link.far = true end
          out.links[#out.links + 1] = link
        end
      end
    end
    node.exits = nil
  end
  table.sort(out.links, function(a, b)
    if a.from ~= b.from then return a.from < b.from end
    return a.to < b.to
  end)

  local trail = options.trail or {}
  for i = 1, #trail - 1 do
    local a, b = byNum[trail[i]], byNum[trail[i + 1]]
    if a and b then
      out.trail[#out.trail + 1] = { age = #trail - i, from = a.num, to = b.num, x1 = a.sx, y1 = a.sy, x2 = b.sx, y2 = b.sy }
    end
  end
  return out
end

return {
  LEGEND = LEGEND, PAD = PAD, TRAIL = TRAIL, LEVEL = LEVEL,
  importData = importData, project = project, pushTrail = pushTrail, view = view,
}
