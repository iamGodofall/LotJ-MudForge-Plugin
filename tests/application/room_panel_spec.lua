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
  assert(app.readLine("Cantina") == false, "the name line stays in the terminal")
  assert(app.readLine("Smoke hangs over the bar.") == true)
  assert(app.readLine("A band plays in the corner.") == true)
  assert(app.readLine("Exits: north east.") == false)
  assert(app.readLine("A bartender polishes a glass.") == false, "capture stops at the exits line")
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
