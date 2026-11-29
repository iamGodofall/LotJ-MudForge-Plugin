-- Ground automapper rules (ROOM-03), ported from the upstream lotj-mudlet-ui
-- mapper (src/scripts/mapper/mapper.lua: dirs, pushMoveDir, processCurrentRoom,
-- onEnterRoom). Pure: plain tables in, plain tables out.
--
-- MudForge's map grows y southward (north is y - 1, guide §11.5), so the
-- upstream Mudlet offsets keep x and z and flip y.

-- Upstream `dirs`, in its order, with MudForge offsets.
local DIRS = {
  { short = "n", long = "north", rev = "s", dx = 0, dy = -1, dz = 0 },
  { short = "ne", long = "northeast", rev = "sw", dx = 1, dy = -1, dz = 0 },
  { short = "nw", long = "northwest", rev = "se", dx = -1, dy = -1, dz = 0 },
  { short = "e", long = "east", rev = "w", dx = 1, dy = 0, dz = 0 },
  { short = "w", long = "west", rev = "e", dx = -1, dy = 0, dz = 0 },
  { short = "s", long = "south", rev = "n", dx = 0, dy = 1, dz = 0 },
  { short = "se", long = "southeast", rev = "nw", dx = 1, dy = 1, dz = 0 },
  { short = "sw", long = "southwest", rev = "ne", dx = -1, dy = 1, dz = 0 },
  { short = "u", long = "up", rev = "d", dx = 0, dy = 0, dz = 1 },
  { short = "d", long = "down", rev = "u", dx = 0, dy = 0, dz = -1 },
}
-- Upstream fallback order when no move and no matching stub is known.
local FALLBACK = { "n", "e", "w", "s", "ne", "nw", "se", "sw", "u", "d" }

-- dir("n" / "North " / ...): the direction entry, or nil (upstream dirObj).
local function dir(name)
  if type(name) ~= "string" then return nil end
  name = name:match("^%s*(.-)%s*$"):lower()
  for _, entry in ipairs(DIRS) do
    if name == entry.short or name == entry.long then return entry end
  end
  return nil
end

-- vnum(value): Room.Info may send the vnum as a string; the map wants a number.
local function vnum(value)
  local number = tonumber(value)
  if number and number == math.floor(number) and number > 0 then return number end
  return nil
end

-- exits(value): { [short] = true } and closed doors { [short] = true }.
-- Upstream reads Room.Info exits as dir → state, where "C" is a closed door;
-- a plain list of direction names is accepted too.
local function exits(value)
  local open, closed = {}, {}
  if type(value) == "table" then
    for key, state in pairs(value) do
      local entry = dir(type(key) == "string" and key or state)
      if entry then
        open[entry.short] = true
        if type(key) == "string" and state == "C" then closed[entry.short] = true end
      end
    end
  end
  return open, closed
end

local function sorted(set)
  local list = {}
  for _, entry in ipairs(DIRS) do
    if set[entry.short] then list[#list + 1] = entry.short end
  end
  return list
end

local function has(list, short)
  for _, item in ipairs(list or {}) do
    if item == short then return true end
  end
  return false
end

-- area(info, shipName): the map area — the planet, or the ship's name aboard
-- (upstream mappingArea / cached_area), or nil when unknown.
local function area(info, shipName)
  return info.planet or shipName
end

-- settleMove(queue, exitsHere): upstream "moving between visible and
-- non-visible rooms": when the room has no exit back for the first queued
-- move, a later queued move that has one is used instead (and the last room
-- is not trusted). Returns move entry or nil, the rest of the queue, trusted.
local function settleMove(queue, exitsHere)
  local rest = {}
  for i = 2, #queue do rest[#rest + 1] = queue[i] end
  local move = queue[1]
  if not move or exitsHere[move.rev] or #rest == 0 then return move, rest, true end
  local found
  while #rest > 0 do
    local candidate = table.remove(rest, 1)
    if exitsHere[candidate.rev] then found = candidate end
  end
  if found then return found, rest, false end
  return move, rest, true
end

-- place(last, move, stubsHere): MudForge coordinates for a new room.
-- last = { x, y, z, stubs } of the room we came from (same area) or nil.
local function place(last, move, stubsHere)
  if not last then return 0, 0, 0 end
  local entry = move
  if not entry then
    for _, short in ipairs(last.stubs or {}) do
      local candidate = dir(short)
      if candidate and has(stubsHere, candidate.rev) then entry = candidate break end
    end
  end
  if not entry then
    for _, short in ipairs(FALLBACK) do
      if not has(last.stubs, short) then entry = dir(short) break end
    end
  end
  return last.x + entry.dx, last.y + entry.dy, last.z + entry.dz
end

-- plan(info, last, move, shipName): what to write for the room in `info`
-- (a merged Room.Info). last = { vnum, x, y, z, area, stubs } or nil.
-- Returns nil without a usable vnum, else
-- { vnum, name, area, x, y, z, stubs, doors, link = { from, dir, back } | nil }.
local function plan(info, last, move, shipName)
  local id = vnum(info.vnum)
  if not id then return nil end
  local open, closed = exits(info.exits)
  local stubs = sorted(open)
  local here = area(info, shipName)
  if last and last.area ~= here then last = nil end
  local x, y, z = place(last, move, stubs)
  local link
  if last and move then
    link = { from = last.vnum, dir = move.short, back = open[move.rev] and move.rev or nil }
  end
  return { vnum = id, name = info.name or "", area = here or "", x = x, y = y, z = z,
    stubs = stubs, doors = sorted(closed), link = link }
end

return {
  DIRS = DIRS, dir = dir, vnum = vnum, exits = exits, area = area,
  settleMove = settleMove, place = place, plan = plan,
}
