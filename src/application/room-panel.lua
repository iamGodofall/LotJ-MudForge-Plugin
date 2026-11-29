-- Room panel use case (ROOM-01): keeps the current room from Room.Info and
-- the description lines that follow the room-name line.
--
-- ports:
--   rules     src/domain/room.lua
--   classify  game-line classify(line, context) → { kind } (FND-05)
--   publish   publish(snapshot) — { vnum, name, planet, exits, description }
--   gag       gag() → true when description lines should leave the terminal
--             (panel visible and the room_panel_gag setting on)
--   send      send(command) → true when sent; used by move(dir)
local RECENT = 30

local function new(ports)
  local rules = ports.rules
  local room, reading = nil, false
  local recent = {}

  local function snapshot()
    local current = room or { exits = {}, description = {} }
    return {
      vnum = current.vnum, name = current.name, planet = current.planet,
      exits = current.exits, description = current.description,
    }
  end
  local function publish() ports.publish(snapshot()) end

  local function isDescription(line)
    local kind = ports.classify(line, { roomName = room.name }).kind
    return not rules.endsDescription(line, kind) and #room.description < rules.MAX_LINES
  end

  -- The text came before Room.Info: take the lines after the name line.
  local function catchUp()
    reading = false
    for index = #recent, 1, -1 do
      if rules.isNameLine(recent[index], room.name) then
        reading = true
        for after = index + 1, #recent do
          if not isDescription(recent[after]) then reading = false break end
          room.description[#room.description + 1] = recent[after]
        end
        break
      end
    end
    recent = {}
  end

  -- observeRoom(packet): one Room.Info packet, possibly partial.
  local function observeRoom(packet)
    local old = room
    room = rules.merge(room, packet)
    if rules.isNew(old, room) then catchUp() end
    publish()
  end

  -- readLine(line): true when the line is a description line to gag.
  local function readLine(line)
    if type(line) ~= "string" then return false end
    if room and rules.isNameLine(line, room.name) then
      room.description, reading, recent = {}, true, {}
      publish()
      return false
    end
    if reading then
      if isDescription(line) then
        room.description[#room.description + 1] = line
        publish()
        return ports.gag() == true
      end
      reading = false
    end
    recent[#recent + 1] = line
    if #recent > RECENT then table.remove(recent, 1) end
    return false
  end

  -- move(dir): an exit button. Only the ten direction commands (help NORTH
  -- SOUTH EAST WEST UP DOWN, NORTHEAST ...) are sent.
  local function move(dir)
    for _, entry in ipairs(rules.DIRS) do
      if entry.dir == dir then return ports.send(dir) == true end
    end
    return false
  end

  return { observeRoom = observeRoom, readLine = readLine, snapshot = snapshot, move = move }
end

return { new = new }
