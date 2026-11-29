-- Room panel use case (ROOM-01): keeps the current room from Room.Info and
-- the description lines that follow the room-name line. ROOM-04: also the
-- movement state (ship, follow, taxi, dark room) and an invalid-move effect.
--
-- ports:
--   rules     src/domain/room.lua
--   classify  game-line classify(line, context) → { kind } (FND-05)
--   status    src/domain/room-status.lua (optional; ROOM-04)
--   publish   publish(snapshot) — { vnum, name, planet, exits, description,
--             status = { ship, aboard, following, taxi, dark },
--             effect = { kind = "invalidMove", reason, seq } or nil }
--   gag       gag() → true when description lines should leave the terminal
--             (panel visible and the room_panel_gag setting on)
--   send      send(command) → true when sent; used by move(dir)
local RECENT = 30

local function new(ports)
  local rules = ports.rules
  local room, reading = nil, false
  local recent = {}
  local statusRules = ports.status
  local status = statusRules and statusRules.initial() or {}
  local effect, effects = nil, 0

  local function snapshot()
    local current = room or { exits = {}, description = {} }
    return {
      vnum = current.vnum, name = current.name, planet = current.planet,
      exits = current.exits, description = current.description,
      status = { ship = status.ship, aboard = status.aboard, following = status.following,
        taxi = status.taxi, dark = status.dark },
      effect = effect,
    }
  end
  local function publish() ports.publish(snapshot()) end

  local function classify(line)
    return ports.classify(line, { roomName = room and room.name })
  end
  local function isDescription(line, kind)
    kind = kind or classify(line).kind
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
    if rules.isNew(old, room) then
      if statusRules then status = statusRules.enterRoom(status, room) end
      effect = nil
      catchUp()
    end
    publish()
  end

  -- readLine(line): true when the line is a description line to gag.
  local function readLine(line)
    if type(line) ~= "string" then return false end
    local found = classify(line)
    if found.kind == "room" and statusRules then
      if found.event == "invalidMove" then
        effects = effects + 1
        effect = { kind = "invalidMove", reason = found.data.reason, seq = effects }
      else
        status = statusRules.apply(status, found.event, found.data)
      end
      publish()
    end
    if room and rules.isNameLine(line, room.name) then
      room.description, reading, recent = {}, true, {}
      publish()
      return false
    end
    if reading then
      if isDescription(line, found.kind) then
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
