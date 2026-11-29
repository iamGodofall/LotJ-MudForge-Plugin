-- Room state (ROOM-01): merges partial Room.Info packets and recognises the
-- room-name line and the end of a room description. Pure.
--
-- Room.Info fields follow the upstream lotj-mudlet-ui mapper (onEnterRoom):
-- vnum, name, exits (direction names), planet, x, y, z. MudForge passes only
-- the packet that arrived, so a packet without vnum updates the current room.

-- Upstream mapper.lua `dirs`, in its order.
local DIRS = {
  { short = "n", dir = "north" }, { short = "ne", dir = "northeast" },
  { short = "nw", dir = "northwest" }, { short = "e", dir = "east" },
  { short = "w", dir = "west" }, { short = "s", dir = "south" },
  { short = "se", dir = "southeast" }, { short = "sw", dir = "southwest" },
  { short = "u", dir = "up" }, { short = "d", dir = "down" },
}
local MAX_LINES = 30

-- exits(list or dir → vnum map): ordered { dir, short } entries; unknown names dropped.
local function exits(value)
  local present = {}
  if type(value) == "table" then
    for key, item in pairs(value) do
      local name = type(key) == "string" and key or item
      if type(name) == "string" then present[name:lower()] = true end
    end
  end
  local list = {}
  for _, entry in ipairs(DIRS) do
    if present[entry.dir] or present[entry.short] then list[#list + 1] = { dir = entry.dir, short = entry.short } end
  end
  return list
end

local function copyLines(lines)
  local out = {}
  for i, line in ipairs(lines or {}) do out[i] = line end
  return out
end

-- isNew(old, new): new is a different room (vnum or name changed).
local function isNew(old, new)
  return old == nil or old.vnum ~= new.vnum or old.name ~= new.name
end

-- merge(room, packet): a new room table. A packet with another vnum starts fresh.
local function merge(current, packet)
  packet = type(packet) == "table" and packet or {}
  local vnum = tonumber(packet.vnum) or packet.vnum
  local fresh = current == nil or (vnum ~= nil and vnum ~= current.vnum)
  local base = fresh and { exits = {}, description = {} } or current
  local room = {
    vnum = vnum or base.vnum, name = packet.name or base.name, planet = packet.planet or base.planet,
    x = packet.x or base.x, y = packet.y or base.y, z = packet.z or base.z,
    exits = packet.exits ~= nil and exits(packet.exits) or base.exits,
    description = copyLines(base.description),
  }
  if not fresh and room.name ~= current.name then room.description = {} end
  return room
end

-- Upstream checkAmenityLine compares names without spaces and & characters.
local function sameName(a, b)
  return a:gsub("[& ]", ""):lower() == b:gsub("[& ]", ""):lower()
end

-- isNameLine(line, name): the line is the room's name, alone or with an amenity tag.
local function isNameLine(line, name)
  if type(line) ~= "string" or type(name) ~= "string" then return false end
  if sameName(line, name) then return true end
  local tagged = line:match("^(.+) %[[ %w_]+%].*$")
  return tagged ~= nil and sameName(tagged, name)
end

-- endsDescription(line, kind): a blank line, an exits listing, or a line
-- FND-05 classified as anything but other.
local function endsDescription(line, kind)
  return line:match("^%s*$") ~= nil or line:match("^%[?[Ee]xits") ~= nil or kind ~= "other"
end

return {
  DIRS = DIRS, MAX_LINES = MAX_LINES, exits = exits, merge = merge, isNew = isNew,
  isNameLine = isNameLine, endsDescription = endsDescription,
}
