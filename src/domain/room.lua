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

-- flags(line): the room flags tagged on its name line, lower case
-- ("A Simple Hotel Room [HOTEL]" -> { hotel = true }; LotJ HELP 8: HOTEL,
-- Bacta, LIBRARY, WORKSHOP, LOCKER, BANK ...). No tag: an empty set.
local function flags(line)
  local out = {}
  for tag in tostring(line or ""):gmatch("%[([ %w_]+)%]") do
    local word = tag:match("^%s*(.-)%s*$"):lower()
    if word ~= "" then out[word] = true end
  end
  return out
end

-- "Exits: ...", "[Exits: ...]" or LotJ's own "Obvious exits:" block header.
local function isExitsLine(line)
  return line:match("^%[?[Ee]xits") ~= nil or line:match("^Obvious exits") ~= nil
end

-- exitLine("East  - Enter The Game World") -> "east", "Enter The Game World":
-- one line of LotJ's "Obvious exits:" block; nil for anything else.
local function exitLine(line)
  if type(line) ~= "string" then return nil end
  local word, where = line:match("^%s*(%a+)%s+%-%s+(.-)%s*$")
  if not word then return nil end
  word = word:lower()
  for _, entry in ipairs(DIRS) do
    if entry.dir == word then return entry.dir, where end
  end
  return nil
end

-- A prompt like HELP A's example `<20hp 10bp 20mv>`, LotJ's default
-- `Health: 100%  Movement: 100%` (seen live in the Newbie Academy), its
-- other defaults (HELP PROMPT FPROMPT: "Health: 500/500 [OOC..", "HP: 500/500
-- [OOC..", "{Tone: none } {Time..", "{Health: 500/500}..") and the deck prompt.
local function isPromptLine(line)
  return line:match("^<[^>]*%d+hp[^>]*>") ~= nil or line:match("^%s*Health:%s*%d+[%%/]") ~= nil
    or line:match("^%s*HP:%s*%d+/%d+") ~= nil or line:match("^%s*{Tone:") ~= nil or line:match("^%s*{Health:%s*%d") ~= nil
end

-- endsListing(line, kind): the room's contents end at a blank line, a
-- prompt, a tagged notice ("[INFO] MXP ..." from the client at login,
-- "[WARINFO] ..." from the game) or a line FND-05 classified as anything but other.
local function endsListing(line, kind)
  return line:match("^%s*$") ~= nil or isPromptLine(line) or line:match("^%s*%[%u[%u ]*%]%s") ~= nil or kind ~= "other"
end

-- endsDescription(line, kind): as endsListing, or the exits line.
local function endsDescription(line, kind)
  return endsListing(line, kind) or isExitsLine(line)
end

-- ROOM-02 right-click commands on a listed entity, each with its help topic
-- in docs/reference/lotj-commands.json. A listing line does not name the
-- target keyword, so the command is prefilled for the player to finish.
local ENTITY_ACTIONS = {
  { id = "look", command = "look", help = "EXAMINE LOOK", syntax = "look <character> / look <object>" },
  { id = "glance", command = "glance", help = "GLANCE", syntax = "glance <victim>" },
  { id = "consider", command = "consider", help = "CONSIDER", syntax = "consider <character>" },
  { id = "follow", command = "follow", help = "FOLLOW GROUP", syntax = "follow <character>;" },
  -- UI-09: talking to or handing something to a person sits on the person.
  { id = "tell", command = "tell", help = "TELL REPLY", syntax = "tell <character> <message>" },
  { id = "sayto", command = "sayto", help = "SAYTO", syntax = "sayto <victim> <message>" },
  { id = "give", command = "give", help = "DROP GET GIVE PUT TAKE", syntax = "give <object> <character>" },
  { id = "get", command = "get", help = "DROP GET GIVE PUT TAKE", syntax = "get <object>" },
  { id = "kill", command = "kill", help = "KILL MURDER", syntax = "kill <victim>" },
}

local function entityCommand(id)
  for _, action in ipairs(ENTITY_ACTIONS) do
    if action.id == id then return action.command end
  end
end

-- ROOM-09: who or what came or went, from LotJ's own lines (live 2026-12-03:
-- "Dax Morrow arrives from the south." / "Dax Morrow leaves north."; the
-- rest are SMAUG's act() lines LotJ keeps). { change = "add"|"remove", who }
-- or nil. `who` is the name as the line gives it ("A Kafrene Denizen").
local PRESENCE = {
  { "^(.-) arrives from .+%.$", "add" },
  { "^(.-) has arrived%.$", "add" },
  { "^(.-) leaves %a+%.$", "remove" },
  { "^(.-) has left%.$", "remove" },
  { "^%S.- drops (.-)%.$", "add" },
  { "^%S.- gets (.-)%.$", "remove" },
  { "^(.-) crumbles into dust%.$", "remove" },
  { "^(.-) decays into dust%.$", "remove" },
  { "^(.-) dissolves into nothing%.?$", "remove" },
}
local function presence(line)
  if type(line) ~= "string" or line:match("^You ") then return nil end
  for _, rule in ipairs(PRESENCE) do
    local who = line:match(rule[1])
    if who and who:match("%S") and #who <= 60 then return { change = rule[2], who = who } end
  end
  return nil
end

-- names(line, who): the HERE line is about who ("A Kafrene Denizen is
-- standing here." starts with "A Kafrene Denizen"), case and leading article ignored.
local function bare(text)
  return (text:lower():gsub("^%s+", ""):gsub("^an? ", ""):gsub("^the ", ""))
end
-- The name ends where the listing's verb starts ("is", "lies", "rests"...): a
-- lower-case word, punctuation or the end, so "A Kafrene" is not "A Kafrene Denizen".
local function names(line, who)
  local text, name = line:gsub("^%s+", ""), bare(who)
  local a = bare(text)
  local rest = text:sub(#text - #a + #name + 1)
  return name ~= "" and a:sub(1, #name) == name and (rest == "" or rest:match("^%p") ~= nil or rest:match("^%s+%l") ~= nil)
end

return {
  DIRS = DIRS, MAX_LINES = MAX_LINES, exits = exits, merge = merge, isNew = isNew,
  isNameLine = isNameLine, flags = flags, endsDescription = endsDescription, isExitsLine = isExitsLine, exitLine = exitLine,
  isPromptLine = isPromptLine, endsListing = endsListing,
  ENTITY_ACTIONS = ENTITY_ACTIONS, entityCommand = entityCommand, presence = presence, names = names,
}
