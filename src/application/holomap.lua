-- Holomap use case (HOLOMAP): our own map window. It merges the upstream
-- starter map into MudForge's map on the map's first load, then draws the
-- current area and floor from the Mapper API, follows the player from
-- Room.Info (through the ground map's single listener) and walks on click
-- through the ground mapper.
--
-- ports:
--   rules    src/domain/holomap.lua
--   starter  src/domain/starter-map.lua ({ rooms })
--   map      Mapper API adapter (src/adapters/ui/lotj-holomap.lua):
--     exists(vnum) → bool; room(vnum) → getMapRoom table | nil;
--     areaRooms(area) → list of vnums; symbol(vnum) → string | nil;
--     player() → vnum | nil; import(data, done(result))
--   publish  publish(view) — the window draws it
--   walk     walk(vnum) → bool — the ground mapper's click (map_click_walk)
--   report   report(text) — one line to the player

local function new(ports)
  local rules, map = ports.rules, ports.map
  local current, area, floor
  local trail = {}

  -- place(): area and floor of the current room, when the map has it.
  local function place()
    local room = current and map.room(current)
    if not room then return false end
    area, floor = room.area, room.z
    return true
  end

  local function snapshot()
    local rooms = {}
    if area then
      for _, vnum in ipairs(map.areaRooms(area) or {}) do
        local room = map.room(vnum)
        if room then
          local entry = { num = vnum, name = room.name, x = room.x, y = room.y, z = room.z, exits = room.exits }
          entry.symbol = map.symbol(vnum)
          rooms[#rooms + 1] = entry
        end
      end
    end
    return rules.view(rooms, { area = area, floor = floor, current = current, trail = trail })
  end

  local function refresh()
    ports.publish(snapshot())
  end

  -- roomInfo(vnum): the room the ground mapper just settled on.
  local function roomInfo(vnum)
    if vnum == nil or vnum == current then return false end
    current = vnum
    trail = rules.pushTrail(trail, vnum)
    if not place() then area, floor = nil, nil end
    refresh()
    return true
  end

  -- mapReady(): onMapReady. Merge the starter map when the map lacks it,
  -- start from the mapper's stored player room, and draw.
  local function mapReady()
    local data = rules.importData(ports.starter.rooms, map.exists)
    if data then
      map.import(data, function(result)
        if type(result) ~= "table" then return end
        if result.success == false then
          ports.report("starter map not imported: " .. tostring(result.error))
        else
          ports.report("starter map: " .. tostring(result.roomsAdded or 0) .. " rooms added")
        end
        place()
        refresh()
      end)
    end
    if current == nil then
      current = map.player()
      trail = rules.pushTrail(trail, current)
    end
    place()
    refresh()
  end

  -- mapUpdated(): the map changed (onMapUpdate); redraw what is there now.
  local function mapUpdated()
    place()
    refresh()
  end

  -- floor(z): the floor selector.
  local function pickFloor(z)
    z = tonumber(z)
    for _, level in ipairs(snapshot().floors) do
      if level == z then
        floor = z
        refresh()
        return true
      end
    end
    return false
  end

  -- click(vnum): walk there (upstream gotoVnum through the ground mapper).
  local function click(vnum)
    vnum = tonumber(vnum)
    if not vnum or vnum == current then return false end
    if ports.walk(vnum) then return true end
    ports.report("click walk is off: lotj-set map_click_walk on")
    return false
  end

  -- recenter(): back to the player's own area and floor.
  local function recenter()
    place()
    refresh()
  end

  return { mapReady = mapReady, mapUpdated = mapUpdated, roomInfo = roomInfo, floor = pickFloor, recenter = recenter,
    click = click, refresh = refresh, snapshot = snapshot }
end

return { new = new }
