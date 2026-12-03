-- Room panel use case (ROOM-01, src/application/room-panel.lua).
local rules = dofile("src/domain/room.lua")
local gameLine = dofile("src/domain/game-line.lua").new({ chat = dofile("src/domain/chat-line.lua") })
local application = dofile("src/application/room-panel.lua")

local sent = {}
local function make(gag)
  local published = {}
  local app = application.new({
    send = function(command) sent[#sent + 1] = command; return true end,
    rules = rules, classify = gameLine.classify,
    publish = function(snapshot) published[#published + 1] = snapshot end,
    gag = function() return gag end,
  })
  return app, published
end

do -- GMCP first: the description after the name line is captured and gagged
  local app, published = make(true)
  app.observeRoom({ vnum = 5, name = "Cantina", exits = { "east", "north" } })
  local snap = published[#published]
  assert(snap.name == "Cantina" and #snap.exits == 2 and snap.exits[1].dir == "north" and #snap.description == 0)
  assert(app.readLine("Cantina") == true, "the name line is the card's title")
  assert(app.readLine("Smoke hangs over the bar.") == true)
  assert(app.readLine("A band plays in the corner.") == true)
  assert(app.readLine("Exits: north east.") == true, "the exits are on the card")
  assert(app.readLine("A bartender polishes a glass.") == true, "so is what is here")
  assert(app.readLine("") == false, "a blank line ends the room text")
  snap = published[#published]
  assert(#snap.description == 2 and snap.description[2] == "A band plays in the corner.")
  print("PASS: description lines after the name are captured and gagged")
end

do -- text first: lines already shown fill the panel, the rest is gagged
  local app, published = make(true)
  app.observeRoom({ vnum = 1, name = "Street" })
  assert(app.readLine("Market [Bank]") == false)
  assert(app.readLine("Stalls line the square.") == false, "room not known yet: shown")
  app.observeRoom({ vnum = 2, name = "Market", exits = { "west" } })
  local snap = published[#published]
  assert(snap.name == "Market" and snap.description[1] == "Stalls line the square.")
  assert(app.readLine("Vendors shout prices.") == true, "still inside the description")
  assert(app.readLine("") == false)
  assert(#published[#published].description == 2)
  print("PASS: Room.Info after the text fills the panel from recent lines")
end

do -- gag off (panel hidden or setting off): captured, never removed
  local app, published = make(false)
  app.observeRoom({ vnum = 9, name = "Hangar" })
  app.readLine("Hangar")
  assert(app.readLine("Ships wait in rows.") == false)
  assert(published[#published].description[1] == "Ships wait in rows.")
  print("PASS: with the gag off the description stays in the terminal")
end

do -- a comms line ends the description; the line cap holds; look repeats
  local app, published = make(true)
  app.observeRoom({ vnum = 3, name = "Bay" })
  app.readLine("Bay")
  assert(app.readLine("Han Solo says 'Punch it.'") == false)
  app.readLine("Bay")
  for i = 1, rules.MAX_LINES + 3 do app.readLine("Line " .. i) end
  assert(#published[#published].description == rules.MAX_LINES)
  app.readLine("Bay")
  assert(#published[#published].description == 0, "look again restarts the description")
  assert(app.readLine("Same room.") == true)
  assert(app.snapshot().description[1] == "Same room.")
  print("PASS: comms lines end it, the cap holds, a repeated look restarts it")
end

do -- no room yet: nothing captured; non-strings ignored
  local app, published = make(true)
  assert(app.readLine("Anything") == false and app.readLine(nil) == false and #published == 0)
  assert(app.snapshot().name == nil and #app.snapshot().exits == 0)
  for i = 1, 40 do app.readLine("noise " .. i) end
  app.observeRoom({ vnum = 4, name = "Nowhere" })
  assert(#published[#published].description == 0, "no name line in the recent lines")
  print("PASS: without a room nothing is captured")
end

do -- exit buttons send only direction commands
  local app = make(true)
  assert(app.move("north") == true and sent[#sent] == "north")
  assert(app.move("say hi") == false and app.move(nil) == false and #sent == 1)
  print("PASS: move sends only the ten directions")
end

do -- ROOM-04: movement state and the invalid-move effect, nothing printed
  local published = {}
  local app = application.new({
    rules = rules, status = dofile("src/domain/room-status.lua"),
    classify = dofile("src/domain/game-line.lua").new({}).classify,
    publish = function(snapshot) published[#published + 1] = snapshot end,
    gag = function() return true end, send = function() return true end,
  })
  app.observeRoom({ vnum = 1, name = "Pad", planet = "Tatooine" })
  assert(published[#published].status.aboard == false)
  assert(app.readLine("You step through the hatchway of a YT-1300 'Millennium Hawk'.") == false)
  assert(published[#published].status.ship == "Millennium Hawk")
  app.observeRoom({ vnum = 2, name = "Cockpit" })
  local status = published[#published].status
  assert(status.aboard == true and status.ship == "Millennium Hawk", "no planet: aboard")
  app.readLine("You now follow Kyle Katarn.")
  assert(published[#published].status.following == "Kyle Katarn")
  assert(app.readLine("Alas, you cannot go that way.") == false, "the game line stays; no line is added")
  local effect = published[#published].effect
  assert(effect.kind == "invalidMove" and effect.reason == "Alas, you cannot go that way." and effect.seq == 1)
  app.readLine("You are too exhausted.")
  assert(published[#published].effect.seq == 2, "each refusal is a new effect")
  app.readLine("You exit the ship.")
  app.readLine("A taxi picks you up and drives you to a safe location.")
  app.observeRoom({ vnum = 3, name = "Plaza", planet = "Coruscant" })
  status = published[#published].status
  assert(status.taxi == true and status.ship == nil and status.aboard == false)
  assert(published[#published].effect == nil, "a new room clears the effect")
  app.readLine("It is pitch black ... ")
  assert(published[#published].status.dark == true)
  app.observeRoom({ vnum = 4, name = "Street", planet = "Coruscant" })
  status = published[#published].status
  assert(status.dark == false and status.taxi == false and status.following == "Kyle Katarn")
  print("PASS: ROOM-04 ship, follow, taxi, dark room and invalid moves reach the panel")
end

do -- ROOM-02: entities under the exits line; the menu prefills a sourced command
  local published, prefilled = {}, {}
  local app = application.new({
    rules = rules, classify = gameLine.classify,
    publish = function(snapshot) published[#published + 1] = snapshot end,
    gag = function() return true end, send = function() return true end,
    prefill = function(text) prefilled[#prefilled + 1] = text end,
  })
  app.observeRoom({ vnum = 8, name = "Cantina", exits = { "north" } })
  app.readLine("Cantina")
  assert(app.readLine("Smoke hangs over the bar.") == true)
  assert(app.readLine("Exits: north.") == true)
  assert(app.readLine("A Bith musician is standing here.") == true, "entities are on the card")
  assert(app.readLine("A blaster pistol lies on the floor.") == true)
  assert(app.readLine("<20hp 10bp 20mv>") == false)
  app.readLine("A stray line after the prompt.")
  local snap = published[#published]
  assert(#snap.entities == 2 and snap.entities[1] == "A Bith musician is standing here.")
  assert(snap.actions == rules.ENTITY_ACTIONS)
  assert(app.menu("consider:1") == true and prefilled[1] == "consider ")
  assert(app.menu("quit:1") == false and app.menu("look:9") == false and app.menu(nil) == false)
  assert(#prefilled == 1)
  app.readLine("Cantina")
  assert(#published[#published].entities == 0, "a new look clears the list")
  for i = 1, rules.MAX_LINES + 2 do app.readLine(i == 1 and "Exits: north." or ("Thing " .. i)) end
  print("PASS: ROOM-02 entities listed under the exits line; menu prefills sourced commands")
end

do -- ROOM-02: Room.Info after the text replays the listing too; the cap holds
  local published = {}
  local app = application.new({
    rules = rules, classify = gameLine.classify,
    publish = function(snapshot) published[#published + 1] = snapshot end,
    gag = function() return true end, send = function() return true end, prefill = function() end,
  })
  app.observeRoom({ vnum = 1, name = "Street" })
  for _, line in ipairs({ "Market", "Stalls.", "Exits: west.", "A vendor is standing here." }) do app.readLine(line) end
  app.observeRoom({ vnum = 2, name = "Market" })
  local snap = published[#published]
  assert(snap.description[1] == "Stalls." and snap.entities[1] == "A vendor is standing here.")
  app.readLine("Market")
  app.readLine("Exits: west.")
  for i = 1, rules.MAX_LINES + 2 do app.readLine("Crate " .. i) end
  assert(#published[#published].entities == rules.MAX_LINES)
  assert(#app.snapshot().entities == rules.MAX_LINES)
  print("PASS: a late Room.Info replays the listing; the entity cap holds")
end

do -- LotJ's "Obvious exits:" block: direction lines are exits with a destination, the rest entities
  local rules = dofile("src/domain/room.lua")
  local published
  local app = dofile("src/application/room-panel.lua").new({
    rules = rules, classify = function() return { kind = "other" } end,
    publish = function(snapshot) published = snapshot end, gag = function() return true end,
    send = function() return true end, prefill = function() end,
  })
  app.observeRoom({ vnum = 472, name = "Choose A Starting Planet" })
  assert(app.readLine("Choose A Starting Planet [Hotel]") == true, "the name line is the card's title")
  assert(app.readLine("This dazzling spaceport lobby is alive with energy.") == true, "description is gagged")
  app.readLine("")
  app.readLine("Obvious exits:")
  app.readLine("East  - Enter The Game World")
  app.readLine("Kafrene Graduate Shuttle: Destiny")
  app.readLine("A holographic billboard for Arkania hangs in the air.")
  assert(published.description[1]:find("dazzling"))
  assert(#published.exits == 1 and published.exits[1].dir == "east" and published.exits[1].name == "Enter The Game World",
    "a text exit with its destination when Room.Info has none")
  assert(#published.entities == 2 and published.entities[1]:find("Shuttle"), "entities after the exit lines")
  -- Room.Info exits keep their order and gain the destination name.
  app.observeRoom({ vnum = 472, exits = { east = 900, west = 901 } })
  assert(published.exits[1].dir == "east" and published.exits[1].name == "Enter The Game World")
  assert(published.exits[2].dir == "west" and published.exits[2].name == nil)
  -- A new room forgets the old destinations.
  app.observeRoom({ vnum = 900, name = "The Game World", exits = { "south" } })
  assert(published.exits[1].dir == "south" and published.exits[1].name == nil)
  print("PASS: room panel reads LotJ's Obvious exits block")
end

do -- debug() reports the last Room.Info and the reading state
  local rules = dofile("src/domain/room.lua")
  local app = dofile("src/application/room-panel.lua").new({
    rules = rules, classify = function() return { kind = "other" } end,
    publish = function() end, gag = function() return false end, send = function() return true end,
    prefill = function() end,
  })
  local lines = app.debug()
  assert(lines[1]:find("Room.Info: none"), lines[1])
  app.observeRoom({ vnum = 5, name = "Hall", exits = { "north" } })
  app.readLine("Hall")
  lines = table.concat(app.debug(), "\n")
  assert(lines:find("vnum=5") and lines:find("name=Hall") and lines:find("phase=description") and lines:find("north"), lines)
  print("PASS: room panel debug lines")
end

do -- moving on while the old room's exits listing is open: the new room's text is still read
  local rules = dofile("src/domain/room.lua")
  local published
  local app = dofile("src/application/room-panel.lua").new({
    rules = rules, classify = function() return { kind = "other" } end,
    publish = function(snapshot) published = snapshot end, gag = function() return true end,
    send = function() return true end, prefill = function() end,
  })
  app.observeRoom({ vnum = 400, name = "Welcome to Legends of the Jedi!" })
  app.readLine("Welcome to Legends of the Jedi! [Hotel]")
  app.readLine("You made it - Welcome!")
  app.readLine("")
  app.readLine("Obvious exits:")
  app.readLine("North - The Cockpit | Academy Transport Shuttle")
  -- The player walks north: the text comes first, Room.Info after (real client, 2026-11-30).
  app.readLine("The Cockpit | Academy Transport Shuttle  [Hotel]")
  app.readLine("You stand in the cockpit of a small transport shuttle.")
  app.readLine("Obvious exits:")
  app.readLine("South - Passenger Bunks | Academy Transport Shuttle")
  app.readLine("A Twi'lek pilot is steering the shuttle.")
  app.observeRoom({ vnum = 561, name = "The Cockpit | Academy Transport Shuttle", exits = { south = 0 } })
  assert(published.vnum == 561 and published.description[1]:find("cockpit"), "new room description read")
  assert(published.exits[1].dir == "south" and published.exits[1].name == "Passenger Bunks | Academy Transport Shuttle")
  assert(#published.entities == 1 and published.entities[1]:find("Twi'lek"), "old room lines are not entities here")
  print("PASS: a new room's text is read even with the old listing open")
end

do -- walking on after the old listing ended: Room.Info after the text still finds the exits line
  -- Recorded live (web client, 2026-12-01): Rental Garage -> north -> Charlie Block.
  local rules = dofile("src/domain/room.lua")
  local published, retracted = nil, {}
  local app = dofile("src/application/room-panel.lua").new({
    rules = rules, classify = function() return { kind = "other" } end,
    publish = function(snapshot) published = snapshot end, gag = function() return true end,
    send = function() return true end, prefill = function() end,
    retract = function(ids) for _, id in ipairs(ids) do retracted[#retracted + 1] = id end end,
  })
  app.observeRoom({ vnum = 470, name = "Rental Garage | Ring of Kafrene  " })
  app.readLine("Rental Garage | Ring of Kafrene  ", 1)
  app.readLine("This ship garage seems surprisingly empty.", 2)
  app.readLine("Obvious exits:", 3)
  app.readLine("North - Charlie Block | Ring of Kafrene ", 4)
  app.readLine("A chipper Ugnaught is tuning a piece of machinery at his bench.", 5)
  app.readLine("Health: 100%  Movement: 99%", 6)
  app.readLine("Charlie Block | Ring of Kafrene  ", 7)
  app.readLine("A wide array of people make their way through Charlie Block.", 8)
  app.readLine("Obvious exits:", 9)
  app.readLine("North - Main Throughfare | Ring of Kafrene ", 10)
  app.readLine("A shimmering holographic directory of Kafrene hangs in the air here.", 11)
  app.readLine("Health: 100%  Movement: 99%", 12)
  app.observeRoom({ vnum = 465, name = "Charlie Block | Ring of Kafrene  ", exits = { north = 0 } })
  assert(#published.description == 1, "the description stops at the exits line")
  assert(published.exits[1].name == "Main Throughfare | Ring of Kafrene", "the exit is named")
  assert(#published.entities == 1 and published.entities[1]:find("directory"))
  -- The exits block named Charlie Block, so its text was taken at its exits line
  -- (7-9 taken back, 10-11 gagged as they came); the late Room.Info keeps it.
  assert(table.concat(retracted, ",") == "7,8,9", "the room text leaves the terminal, not the prompt: " .. table.concat(retracted, ","))
  print("PASS: an exits line seen while no room text was open is still read when Room.Info comes late")
end

do -- own terminal: Room.Info after the text retracts the description lines already shown
  local function retracting(gagOn)
    local retracted = {}
    local app = application.new({
      rules = rules, classify = gameLine.classify, publish = function() end,
      send = function() return true end, gag = function() return gagOn end,
      retract = function(ids) retracted[#retracted + 1] = ids end,
    })
    app.observeRoom({ vnum = 1, name = "Street" })
    app.readLine("Market [Bank]", 10)
    app.readLine("Stalls line the square.", 11)
    app.readLine("A fountain splashes.") -- a line without an id is never retracted
    app.readLine("Vendors shout.", 13)
    app.observeRoom({ vnum = 2, name = "Market" })
    return retracted
  end
  local retracted = retracting(true)
  assert(#retracted == 1 and table.concat(retracted[1], ",") == "10,11,13",
    "the name and description lines' ids (a line without one stays)")
  assert(#retracting(false) == 0, "gag off: the lines stay")
  -- no retract port, or nothing claimed: no call
  local app = application.new({ rules = rules, classify = gameLine.classify, publish = function() end,
    send = function() return true end, gag = function() return true end })
  app.observeRoom({ vnum = 1, name = "Street" })
  app.readLine("Market", 1)
  app.readLine("Stalls.", 2)
  app.observeRoom({ vnum = 2, name = "Market" })
  local calls = {}
  app = application.new({ rules = rules, classify = gameLine.classify, publish = function() end,
    send = function() return true end, gag = function() return true end,
    retract = function(ids) calls[#calls + 1] = ids end })
  app.observeRoom({ vnum = 1, name = "Street" })
  app.readLine("Market")
  app.observeRoom({ vnum = 2, name = "Market" })
  assert(#calls == 0, "nothing claimed, nothing retracted")
  print("PASS: lines claimed after the fact are retracted from our terminal")
end

do -- a second room with the same name, its text before Room.Info (live 2026-12-03, Shadowhaven Hotel Lobby)
  local app, published = make(true)
  app.observeRoom({ vnum = 100, name = "Lobby" })
  for _, line in ipairs({ "Lobby", "Plush carpet.", "Obvious exits:", "West  - Lobby", "A clerk is here.", "" }) do app.readLine(line) end
  for _, line in ipairs({ "Lobby", "Tall windows.", "Obvious exits:", "East  - Lobby", "A bellhop is here.", "" }) do app.readLine(line) end
  app.observeRoom({ vnum = 101, name = "Lobby", exits = { "east" } })
  local snap = published[#published]
  assert(snap.description[1] == "Tall windows." and snap.entities[1] == "A bellhop is here." and snap.exits[1].name == "Lobby")
  print("PASS: a room sharing the last room's name keeps its text when Room.Info comes after it")
end

do -- ROOM-08: each HERE row keeps the game's own colours (the raw line), also when replayed
  local published = {}
  local app = application.new({
    rules = rules, classify = gameLine.classify,
    publish = function(snapshot) published[#published + 1] = snapshot end,
    gag = function() return true end, send = function() return true end, prefill = function() end,
  })
  app.observeRoom({ vnum = 9, name = "Cantina", exits = { "north" } })
  app.readLine("Cantina")
  app.readLine("Exits: north.")
  app.readLine("A Twi'lek is standing here.", 4, "\27[1;34mA Twi'lek\27[0m is standing here.")
  app.readLine("A crate.")
  local snap = published[#published]
  assert(snap.entityRaws[1] == "\27[1;34mA Twi'lek\27[0m is standing here." and snap.entityRaws[2] == "A crate.")
  -- Room.Info after its text: the replay keeps the raw lines too.
  app.readLine("Back Room", 5, "Back Room")
  app.readLine("Exits: south.")
  app.readLine("A Rodian is sitting here.", 7, "\27[32mA Rodian\27[0m is sitting here.")
  app.observeRoom({ vnum = 10, name = "Back Room", exits = { "south" } })
  snap = published[#published]
  assert(snap.entities[1] == "A Rodian is sitting here." and snap.entityRaws[1]:find("\27[32m", 1, true))
  print("PASS: ROOM-08 HERE rows keep the game's colours")
end

do -- live 2026-12-03: no Room.Info for "TRAINING: Basic Commands"; the text alone moves the card
  local app, published = make(true)
  app.observeRoom({ vnum = 540, name = "Entering The Newbie Academy", planet = "Ring of Kafrene", exits = { north = 0, south = 0 } })
  for _, line in ipairs({ "Entering The Newbie Academy", "Welcome to the Newbie Academy!", "Obvious exits:",
    "North - TRAINING: Basic Commands", "South - Entering The Newbie Academy", "A Bothan is lurking here.", "" }) do app.readLine(line) end
  assert(published[#published].name == "Entering The Newbie Academy")
  app.readLine("TRAINING: Basic Commands  ")
  app.readLine("LOOK lets you see the room you are in.")
  app.readLine("")
  assert(app.readLine("Obvious exits:") == true, "the block is the card's")
  local snap = published[#published]
  assert(snap.name == "TRAINING: Basic Commands" and snap.vnum == nil, "named from its title, trimmed: " .. tostring(snap.name))
  assert(snap.description[1] == "LOOK lets you see the room you are in." and snap.planet == "Ring of Kafrene")
  assert(app.readLine("North - Newbie Arrival Port | Ring of Kafrene ") == true)
  assert(app.readLine("South - Entering The Newbie Academy") == true)
  snap = published[#published]
  assert(#snap.exits == 2 and snap.exits[1].dir == "north" and snap.exits[1].name == "Newbie Arrival Port | Ring of Kafrene")
  -- An exits block that follows no known exit's title leaves the card alone.
  app.readLine("")
  app.readLine("Some text")
  app.readLine("Obvious exits:")
  assert(published[#published].name == "TRAINING: Basic Commands")
  print("PASS: a room with no Room.Info is read from its text")
end

do -- ROOM-09: HERE follows who arrives and leaves, without a new look
  local app, published = make(false)
  app.observeRoom({ vnum = 7, name = "Concourse", exits = { "north", "south" } })
  for _, line in ipairs({ "Concourse", "A busy ring.", "Exits: north south.", "A Kafrene Denizen is standing here.", "" }) do app.readLine(line) end
  assert(#published[#published].entities == 1)
  assert(app.readLine("Dax Morrow arrives from the south.") == false, "the line stays in the RP LOG")
  local snap = published[#published]
  assert(#snap.entities == 2 and snap.entities[2] == "Dax Morrow is here.", "an arrival joins HERE")
  assert(snap.entityRaws[2] == "Dax Morrow is here.")
  app.readLine("A Kafrene Denizen leaves north.")
  snap = published[#published]
  assert(#snap.entities == 1 and snap.entities[1] == "Dax Morrow is here." and snap.entityRaws[1] == "Dax Morrow is here.", "a leaver goes")
  local count = #published
  app.readLine("Dax Morrow arrives from the south.")
  assert(#published == count, "already here: no change")
  app.readLine("Kyle drops a datapad.")
  assert(published[#published].entities[2] == "A datapad is here.", "a dropped thing joins, capitalised")
  app.readLine("Kyle gets a datapad.")
  app.readLine("Dax Morrow leaves north.")
  assert(#published[#published].entities == 0)
  count = #published
  app.readLine("Nobody leaves north.")
  assert(#published == count, "not here: no change")
  print("PASS: arrivals and departures update HERE")
end

do -- ROOM-09: no room yet, or the room text still being read: nothing changes
  local app, published = make(false)
  app.readLine("Dax Morrow arrives from the south.")
  assert(#published == 0)
  app.observeRoom({ vnum = 8, name = "Hotel" })
  app.readLine("Hotel")
  assert(app.readLine("Dax Morrow arrives from the south.") == false)
  assert(#published[#published].entities == 0, "while the room text is read, the look's own listing decides")
  print("PASS: presence lines need a known room")
end

do -- live 2026-12-03: after a reload, a bare `look` in a room with no Room.Info names it by its title
  local app, published = make(true)
  app.observeRoom({ vnum = 540, name = "Entering The Newbie Academy", planet = "Ring of Kafrene", exits = { north = 0, south = 0 } })
  assert(app.command("look north") == false and app.command(nil) == false, "only a bare look")
  assert(app.command("look") == true)
  app.readLine("")
  app.readLine("TRAINING: Basic Commands  ")
  app.readLine("LOOK lets you see the room you are in.")
  app.readLine("")
  assert(app.readLine("Obvious exits:") == true)
  local snap = published[#published]
  assert(snap.name == "TRAINING: Basic Commands" and snap.description[1] == "LOOK lets you see the room you are in.")
  -- A look in the card's own room keeps it.
  app.command("l")
  app.readLine("TRAINING: Basic Commands  ")
  app.readLine("Still here.")
  app.readLine("Obvious exits:")
  assert(published[#published].name == "TRAINING: Basic Commands" and published[#published].description[1] == "Still here.")
  print("PASS: a bare look names a room the game sent no Room.Info for")
end
