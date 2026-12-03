-- Room panel use case (ROOM-01): keeps the current room from Room.Info and
-- the description lines that follow the room-name line. ROOM-04: also the
-- movement state (ship, follow, taxi, dark room) and an invalid-move effect.
-- ROOM-02: the lines listed under the exits line are the room's entities;
-- their right-click menu prefills a sourced command (docs/research/room-02-listing.md).
--
-- The room text is read as phases: the name line starts "description"; the
-- exits line moves to "listing"; a blank, prompt or classified line ends it.
--
-- ports:
--   rules     src/domain/room.lua
--   classify  game-line classify(line, context) → { kind } (FND-05)
--   status    src/domain/room-status.lua (optional; ROOM-04)
--   publish   publish(snapshot) — { vnum, name, planet, exits, description,
--             entities, actions, status = { ship, aboard, following, taxi, dark },
--             effect = { kind = "invalidMove", reason, seq } or nil }
--   gag       gag() → true when description lines should leave the terminal
--             (panel visible and the room_panel_gag setting on)
--   send      send(command) → true when sent; used by move(dir)
--   prefill   prefill(text) → puts text in the command line (ROOM-02)
--   retract   retract(ids) (optional) → takes description lines back from our
--             own terminal when Room.Info names the room after its text
--             (readLine's second argument is the line's terminal id)
local RECENT = 30

local function new(ports)
  local rules = ports.rules
  local room, phase = nil, nil
  local recent = {}
  local lastPacket, exitNames = nil, {}
  local statusRules = ports.status
  local status = statusRules and statusRules.initial() or {}
  local effect, effects = nil, 0

  -- Exits: Room.Info's directions (in their order) with the destination the
  -- "Obvious exits:" block named; the text block alone when Room.Info has none.
  local function exitsView(current)
    local out, seen = {}, {}
    for _, exit in ipairs(current.exits or {}) do
      out[#out + 1] = { dir = exit.dir, short = exit.short, name = exitNames[exit.dir] }
      seen[exit.dir] = true
    end
    for _, entry in ipairs(rules.DIRS) do
      if not seen[entry.dir] and exitNames[entry.dir] then
        out[#out + 1] = { dir = entry.dir, short = entry.short, name = exitNames[entry.dir] }
      end
    end
    return out
  end

  local function snapshot()
    local current = room or { exits = {}, description = {}, entities = {} }
    return {
      vnum = current.vnum, name = current.name, planet = current.planet, flags = current.flags,
      exits = exitsView(current), description = current.description, entities = current.entities or {},
      -- ROOM-08: each entity's line with its ANSI colours (the game's own).
      entityRaws = current.entityRaws or {},
      actions = rules.ENTITY_ACTIONS,
      status = { ship = status.ship, aboard = status.aboard, following = status.following,
        taxi = status.taxi, dark = status.dark },
      effect = effect,
    }
  end
  local function publish() ports.publish(snapshot()) end

  local function classify(line)
    return ports.classify(line, { roomName = room and room.name })
  end

  local function startRoomText()
    room.description, room.entities, room.entityRaws, phase = {}, {}, {}, "description"
  end

  -- consume(line, kind): advances the phases; true for a line the room card
  -- shows (description, the exits header and lines, the room's contents).
  local function consume(line, kind, raw)
    if phase == "description" then
      if not rules.endsDescription(line, kind) and #room.description < rules.MAX_LINES then
        room.description[#room.description + 1] = line
        return true
      end
      phase = rules.isExitsLine(line) and "listing" or nil
      return phase == "listing"
    elseif phase == "listing" then
      local dir, where = rules.exitLine(line)
      if dir then
        exitNames[dir] = where
        return true
      elseif rules.endsListing(line, kind) or #room.entities >= rules.MAX_LINES then
        phase = nil
      else
        room.entities[#room.entities + 1] = line
        room.entityRaws[#room.entities] = type(raw) == "string" and raw or line
        return true
      end
    end
    return false
  end

  -- The text came before Room.Info: replay the lines after the name line.
  -- The description lines it claims were already shown, so our terminal is
  -- asked to take them back (only while the gag is on).
  local function catchUp()
    phase = nil
    local claimed = {}
    for index = #recent, 1, -1 do
      if rules.isNameLine(recent[index].text, room.name) then
        startRoomText()
        room.flags = rules.flags(recent[index].text)
        if recent[index].id then claimed[#claimed + 1] = recent[index].id end
        for after = index + 1, #recent do
          local entry = recent[after]
          if consume(entry.text, classify(entry.text).kind, entry.raw) and entry.id then claimed[#claimed + 1] = entry.id end
        end
        break
      end
    end
    recent = {}
    if #claimed > 0 and ports.retract and ports.gag() == true then ports.retract(claimed) end
  end

  -- Live 2026-12-03: some rooms send no Room.Info ("TRAINING: Basic Commands"
  -- in the Newbie Academy). When an exits block opens outside any room text,
  -- the title is the latest line before it that a known exit named; the card
  -- then takes that room from its text (no vnum: the map keeps its place).
  local looked, lookTitle = false, nil -- a bare look was sent; the first line it printed
  local function adopt(text)
    room = { name = (text:gsub("^%s+", ""):gsub("%s+$", "")), planet = room.planet, exits = {}, description = {} }
    exitNames, effect, lookTitle = {}, nil, nil
    catchUp()
    phase = "listing" -- the exits block this line opens
    return true
  end
  local function textRoom()
    -- After a reload no exit names it yet: a bare look's first line is its title.
    for index = #recent - 1, 1, -1 do
      if lookTitle and recent[index].text == lookTitle then return adopt(lookTitle) end
    end
    for index = #recent - 1, 1, -1 do
      local text = recent[index].text
      for _, where in pairs(exitNames) do
        local short = where:match("^(.-)%s*|") or where
        if rules.isNameLine(text, where) or rules.isNameLine(text, short) then return adopt(text) end
      end
    end
    return false
  end

  -- observeRoom(packet): one Room.Info packet, possibly partial.
  local function observeRoom(packet)
    lastPacket = packet
    local old = room
    room = rules.merge(room, packet)
    -- A late Room.Info for the room its text already gave keeps that text.
    local read = old and old.vnum == nil and old.entities and rules.isNameLine(old.name, room.name)
    if old and old.vnum ~= room.vnum and not read then exitNames = {} end
    if rules.isNew(old, room) then
      if statusRules then status = statusRules.enterRoom(status, room) end
      effect = nil
      if read then
        room.description, room.entities, room.entityRaws, room.flags = old.description, old.entities, old.entityRaws, old.flags
      else
        catchUp()
      end
    end
    publish()
  end

  local function observeStatus(found)
    if found.event == "invalidMove" then
      effects = effects + 1
      effect = { kind = "invalidMove", reason = found.data.reason, seq = effects }
    else
      status = statusRules.apply(status, found.event, found.data)
    end
    publish()
  end

  -- ROOM-09: someone or something came or went (rules.presence): HERE
  -- changes without a new look. An arrival shows as "<Who> is here.".
  local function arriveOrLeave(found)
    if not found then return end
    local at
    for i, line in ipairs(room.entities) do if not at and rules.names(line, found.who) then at = i end end
    if found.change == "remove" and at then
      table.remove(room.entities, at)
      table.remove(room.entityRaws, at)
    elseif found.change == "add" and not at and #room.entities < rules.MAX_LINES then
      local line = found.who:sub(1, 1):upper() .. found.who:sub(2) .. " is here."
      room.entities[#room.entities + 1] = line
      room.entityRaws[#room.entities] = line
    else
      return
    end
    publish()
  end

  -- readLine(line, id, raw): true when the line is a description line to gag.
  -- id is the line's own-terminal id (nil when it has none); raw the line
  -- with its ANSI colours (optional).
  local function readLine(line, id, raw)
    if type(line) ~= "string" then return false end
    if looked and line:match("%S") then looked, lookTitle = false, line end
    local found = classify(line)
    if found.kind == "room" and statusRules then observeStatus(found) end
    -- The name line is the room card's title: it leaves the terminal too.
    if room and rules.isNameLine(line, room.name) then
      startRoomText()
      room.flags = rules.flags(line)
      -- Kept: the next room may share this name (live 2026-12-03, Shadowhaven
      -- Hotel Lobby), and its Room.Info, arriving after the text, then finds
      -- this line and replays the text into the new room.
      recent = { { text = line, id = id } }
      publish()
      return ports.gag() == true
    end
    -- Every line is kept: when Room.Info for a new room arrives after its text,
    -- catchUp finds the new name line even if the old room's listing was open,
    -- and replays the exits line too (live: Rental Garage -> Charlie Block).
    recent[#recent + 1] = { text = line, id = id, raw = raw }
    if #recent > RECENT then table.remove(recent, 1) end
    -- LotJ puts a blank line and more text between the description and its
    -- "Obvious exits:" block, so the exits line can open the listing later.
    if not phase and room and rules.isExitsLine(line) then
      if textRoom() then publish(); return ports.gag() == true end
      if room.entities then
        phase = "listing"
        return ports.gag() == true
      end
    end
    if phase then
      local described = consume(line, found.kind, raw)
      publish()
      return described and ports.gag() == true
    end
    if room and room.entities then arriveOrLeave(rules.presence(line)) end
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

  -- menu(choice): a right-click choice "<action>:<entity index>". The line
  -- does not name the target keyword, so the command is prefilled, not sent.
  local function menu(choice)
    local action, index = tostring(choice or ""):match("^(%w+):(%d+)$")
    local entity = room and room.entities and room.entities[tonumber(index or "")]
    local command = action and rules.entityCommand(action)
    if not entity or not command then return false end
    ports.prefill(command .. " ")
    return true
  end

  -- debug(): lines for `lotj-debug room` — the last Room.Info packet and the
  -- reading state, so a player can report what the panel saw.
  local function show(value)
    if type(value) ~= "table" then return tostring(value) end
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = tostring(key) end
    table.sort(keys)
    local parts = {}
    for _, key in ipairs(keys) do
      local item = value[key]
      if item == nil then item = value[tonumber(key)] end
      parts[#parts + 1] = key .. "=" .. (type(item) == "table" and show(item) or tostring(item))
    end
    return "{" .. table.concat(parts, " ") .. "}"
  end
  local function debug()
    local current = room or {}
    local names = {}
    for _, exit in ipairs(exitsView(current)) do names[#names + 1] = exit.dir .. (exit.name and ("=" .. exit.name) or "") end
    return {
      "Room.Info: " .. (lastPacket == nil and "none" or show(lastPacket)),
      "room: vnum=" .. tostring(current.vnum) .. " name=" .. tostring(current.name) .. " phase=" .. tostring(phase),
      "description: " .. #(current.description or {}) .. " lines · people and things: " .. #(current.entities or {})
        .. " · exits: " .. (#names > 0 and table.concat(names, ", ") or "none"),
      "hide the description from the terminal: " .. tostring(ports.gag() == true),
    }
  end

  -- command(text): a sent command; a bare look (LOOK, L) marks its first line as a title.
  local function command(text)
    if type(text) ~= "string" or not (text:lower():match("^%s*look%s*$") or text:lower():match("^%s*l%s*$")) then return false end
    looked, lookTitle = true, nil
    return true
  end

  return { observeRoom = observeRoom, readLine = readLine, command = command, snapshot = snapshot, move = move, menu = menu,
    debug = debug }
end

return { new = new }
