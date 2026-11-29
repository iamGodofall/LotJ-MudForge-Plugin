-- Game-line classifier (FND-05): sorts one clean game line into room, combat,
-- comms, ship, system, prompt or other, with the data it carries. Pure.
--
-- Each rule keeps the regex verbatim from the upstream LotJ/lotj-mudlet-ui
-- trigger it follows (`source`, PCRE as in the triggers.json file named in
-- `trigger`) next to its Lua translation (`match`). tests/test_game_line_regex.py
-- runs every `source` on the fixtures in tests/fixtures/game_lines.tsv, and
-- tests/domain/game_line_spec.lua runs `match` on the same lines.
--
-- Comms, ship and combat lines are read by injected parsers (chat-line,
-- flight-events + radar-scan, and combat-line once that module exists), so
-- each regex has one owner.

local KINDS = { "room", "combat", "comms", "ship", "system", "prompt", "other" }

-- Upstream mapper.lua amenityEnvCodes: amenity name → map symbol.
local AMENITIES = {
  bacta = "B", bank = "B", broadcast = "B", hotel = "H", library = "L",
  locker = "L", package = "P", workshop = "W", ["turbolift landing"] = "L",
  turbolift = "T",
}

local function exact(text)
  return function(line) return line == text and {} or nil end
end

-- Upstream checkAmenityLine: the name must be the current room's, compared
-- without spaces and & characters, and the amenity must be a known one.
local function sameRoom(a, b)
  return a:gsub("[& ]", ""):lower() == b:gsub("[& ]", ""):lower()
end

local RULES = {
  -- triggers/mapper/triggers.json
  { trigger = "mapper/dark-room", kind = "room", event = "darkRoom",
    source = [[^It is pitch black ... $]],
    match = function(line) return line:match("^It is pitch black ... $") and {} or nil end },
  { trigger = "mapper/hail", kind = "room", event = "taxi",
    source = [[A taxi picks you up and drives you to a safe location.]],
    match = exact("A taxi picks you up and drives you to a safe location.") },
  { trigger = "mapper/enter-ship", kind = "room", event = "enterShip",
    source = [[^You enter .+ '(?<ship_name>.+)'\.$]],
    match = function(line)
      local ship = line:match("^You enter .+ '(.+)'%.$")
      return ship and { ship = ship } or nil
    end },
  { trigger = "mapper/enter-ship", kind = "room", event = "enterShip",
    source = [[^You step through the hatchway of .+ '(?<ship_name>.+)'\.$]],
    match = function(line)
      local ship = line:match("^You step through the hatchway of .+ '(.+)'%.$")
      return ship and { ship = ship } or nil
    end },
  { trigger = "mapper/exit-ship", kind = "room", event = "exitShip",
    source = [[^You exit the ship\.$]],
    match = function(line) return line == "You exit the ship." and {} or nil end },
  { trigger = "mapper/room-amenities", kind = "room", event = "amenity",
    source = [[^(.+) \[([ \w]+)\].*$]],
    match = function(line, context)
      local room, amenity = line:match("^(.+) %[([ %w_]+)%].*$")
      local symbol = amenity and AMENITIES[amenity:lower()]
      if not symbol or not context.roomName or not sameRoom(room, context.roomName) then return nil end
      return { room = room, amenity = amenity, symbol = symbol }
    end },
  { trigger = "mapper/invalid-dir", kind = "room", event = "invalidMove",
    source = [[^Alas, you cannot go that way.$]],
    match = function(line) return line:match("^Alas, you cannot go that way.$") and { reason = line } or nil end },
  { trigger = "mapper/invalid-dir", kind = "room", event = "invalidMove",
    source = [[^The .* is closed.$]],
    match = function(line) return line:match("^The .* is closed.$") and { reason = line } or nil end },
  { trigger = "mapper/invalid-dir", kind = "room", event = "invalidMove",
    source = [[^You can't go that way,]],
    match = function(line) return line:match("^You can't go that way,") and { reason = line } or nil end },
  { trigger = "mapper/invalid-dir", kind = "room", event = "invalidMove",
    source = [[^You can't do that sitting down.$]],
    match = function(line) return line:match("^You can't do that sitting down.$") and { reason = line } or nil end },
  { trigger = "mapper/invalid-dir", kind = "room", event = "invalidMove",
    source = [[^Nah... You feel too relaxed...$]],
    match = function(line) return line:match("^Nah... You feel too relaxed...$") and { reason = line } or nil end },
  { trigger = "mapper/invalid-dir", kind = "room", event = "invalidMove",
    source = [[^In your dreams, or what\?$]],
    match = function(line) return line == "In your dreams, or what?" and { reason = line } or nil end },
  { trigger = "mapper/invalid-dir", kind = "room", event = "invalidMove",
    source = [[^You are too exhausted.$]],
    match = function(line) return line:match("^You are too exhausted.$") and { reason = line } or nil end },
  { trigger = "mapper/invalid-dir", kind = "room", event = "invalidMove",
    source = [[^That room is private right now.$]],
    match = function(line) return line:match("^That room is private right now.$") and { reason = line } or nil end },
  { trigger = "mapper/follow", kind = "room", event = "follow",
    source = [[^You now follow (?<followed>.+?)\.$]],
    match = function(line)
      local target = line:match("^You now follow (.-)%.$")
      return target and target ~= "" and { target = target } or nil
    end },
  -- triggers/extras/triggers.json (exactMatch)
  { trigger = "extras/study", kind = "system", event = "study",
    source = [[After some time studying you feel you know more.]],
    match = exact("After some time studying you feel you know more.") },
  { trigger = "extras/study", kind = "system", event = "study",
    source = [[You study it for some time, but fail to learn anything about it.]],
    match = exact("You study it for some time, but fail to learn anything about it.") },
  { trigger = "extras/study", kind = "system", event = "study",
    source = [[Copyover recovery complete.]],
    match = exact("Copyover recovery complete.") },
  { trigger = "extras/ponder", kind = "system", event = "ponder",
    source = [[You ponder for some time, but fail to figure anything out.]],
    match = exact("You ponder for some time, but fail to figure anything out.") },
  { trigger = "extras/ponder", kind = "system", event = "ponder",
    source = [[You ponder for some time, and things seem clearer.]],
    match = exact("You ponder for some time, and things seem clearer.") },
  { trigger = "extras/bot_halt", kind = "system", event = "botHalt",
    source = [[Botting time limit reached.]],
    match = exact("Botting time limit reached.") },
  { trigger = "extras/bot_resume", kind = "system", event = "botResume",
    source = [[You may now bot again.]],
    match = exact("You may now bot again.") },
  { trigger = "extras/afk", kind = "system", event = "afk",
    source = [[You are now afk.]],
    match = exact("You are now afk.") },
  { trigger = "extras/afk", kind = "system", event = "afk",
    source = [[You must turn off AFK first! Type AFK to toggle it off.]],
    match = exact("You must turn off AFK first! Type AFK to toggle it off.") },
  { trigger = "extras/not_afk", kind = "system", event = "notAfk",
    source = [[You are no longer afk.]],
    match = exact("You are no longer afk.") },
}

local function result(kind, event, data)
  return { kind = kind, event = event, data = data or {} }
end

-- new(parsers): parsers.chat.read(line), parsers.flight.classify(line),
-- parsers.radar.read(line) and parsers.combat.read(line) are optional; a
-- missing one is skipped. Returns { classify = function(line, context) }.
-- context.provisional (MudForge `line` event) marks a prompt; context.roomName
-- (the last Room.Info name) lets the amenity rule check the room.
local function new(parsers)
  parsers = parsers or {}

  local function classify(line, context)
    context = context or {}
    if type(line) ~= "string" or line == "" then return result("other") end
    if context.provisional then return result("prompt", "prompt", { text = line }) end

    local combat = parsers.combat and parsers.combat.read(line)
    if combat then return result("combat", combat.event, combat) end
    local chat = parsers.chat and parsers.chat.read(line)
    if chat then return result("comms", chat.channel, chat) end
    for _, rule in ipairs(RULES) do
      local data = rule.match(line, context)
      if data then return result(rule.kind, rule.event, data) end
    end
    local flight = parsers.flight and parsers.flight.classify(line)
    if flight then return result("ship", flight) end
    local radar = parsers.radar and parsers.radar.read(line)
    if radar then return result("ship", radar.kind, radar) end
    return result("other")
  end

  return { classify = classify }
end

return { new = new, RULES = RULES, KINDS = KINDS, AMENITIES = AMENITIES }
