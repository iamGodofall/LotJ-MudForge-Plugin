-- Pure domain spec for room state (ROOM-01, src/domain/room.lua).
local room = dofile("src/domain/room.lua")

local exits = room.exits({ "south", "north", "up", "bogus", "ne" })
assert(#exits == 4 and exits[1].dir == "north" and exits[1].short == "n",
  "upstream mapper order; short names accepted; unknown dropped")
assert(exits[2].dir == "northeast" and exits[3].dir == "south" and exits[4].dir == "up")
local keyed = room.exits({ west = 12, east = 13 })
assert(#keyed == 2 and keyed[1].dir == "east" and keyed[2].dir == "west", "a dir → vnum map uses its keys")
assert(#room.exits(nil) == 0 and #room.exits("north") == 0)
print("PASS: exits follow the upstream direction order")

local a = room.merge(nil, { vnum = "100", name = "Docking Bay 7", exits = { "north" }, planet = "Tatooine" })
assert(a.vnum == 100 and a.name == "Docking Bay 7" and #a.exits == 1 and a.planet == "Tatooine",
  "a string vnum becomes a number")
assert(#a.description == 0)
a.description = { "Sand drifts in." }
local b = room.merge(a, { exits = { "north", "south" } })
assert(b.vnum == 100 and b.name == "Docking Bay 7" and #b.exits == 2 and b.description[1] == "Sand drifts in.",
  "a partial packet keeps the other fields")
assert(room.isNew(a, b) == false)
local c = room.merge(b, { vnum = 101, name = "Street" })
assert(c.vnum == 101 and #c.exits == 0 and #c.description == 0 and c.planet == nil, "a new vnum starts fresh")
assert(room.isNew(b, c) and room.isNew(nil, c))
local d = room.merge(c, { name = "Alley" })
assert(room.isNew(c, d) and d.vnum == 101, "a new name without vnum is a new room too")
assert(room.merge(nil, "junk").name == nil)
print("PASS: partial Room.Info packets merge; a new room starts fresh")

assert(room.isNameLine("Docking Bay 7", "Docking Bay 7"))
assert(room.isNameLine("Docking  Bay&7", "Docking Bay 7"), "spaces and & ignored like upstream")
assert(room.isNameLine("Coruscant Bank [Bank]", "Coruscant Bank"), "amenity tag after the name")
for _, prompt in ipairs({ "Health: 100%  Movement: 100%", "Health: 500/500 [OOC: ||||||][ ] Movement:  1000/1000 >",
  "HP: 500/500 [OOC: ||||||] Time: [ day ] Tone: [ none ] Movement: 100% >", "{Tone: none } {Time: day } {Ambience: average }",
  "{Health: 500/500} {OOC:||||||} [*] {Movement: 1000/1000} []", "Health: 1/2  Movement: 3/4  Tone: none  Time: day  Ambience: loud  OOC: 6" }) do
  assert(room.isPromptLine(prompt), prompt)
end
assert(not room.isPromptLine("Health care is free here."), "not a prompt")
local tagged = room.flags("A Simple Hotel Room [HOTEL] [ Bacta ]")
assert(tagged.hotel and tagged.bacta and next(room.flags("Docking Bay 7")) == nil and next(room.flags(nil)) == nil)
assert(not room.isNameLine("Docking Bay 8", "Docking Bay 7"))
assert(not room.isNameLine("Docking Bay 7", nil) and not room.isNameLine(nil, "x"))
print("PASS: the room-name line is recognised")

assert(room.endsDescription("", "other") and room.endsDescription("   ", "other"))
assert(room.endsDescription("Exits: north south.", "other"))
assert(room.endsDescription("[Exits: north]", "other"))
assert(room.endsDescription("Han says 'hi'", "comms"))
assert(not room.endsDescription("Sand drifts in.", "other"))
assert(room.MAX_LINES >= 10)
print("PASS: blank, Exits and classified lines end a description")

-- ROOM-02: the listing under the exits line, and the sourced menu commands.
assert(room.isExitsLine("Exits: north.") and room.isExitsLine("[Exits: n s]") and not room.isExitsLine("exit"))
assert(room.isPromptLine("<20hp 10bp 20mv>") and room.isPromptLine("<20hp 10bp 20mv> "), "HELP A prompt")
assert(not room.isPromptLine("<Kyle> hi"))
-- LotJ's default prompt (recorded live, Newbie Academy 2026-12-01).
assert(room.isPromptLine("Health: 100%  Movement: 100%") and room.isPromptLine("Health: 7%  Movement: 100%  Force: 50%"))
assert(not room.isPromptLine("Health clinics line the street."))
assert(room.endsListing("Health: 100%  Movement: 100%", "other"), "the prompt ends the room's contents")
assert(room.endsDescription("<20hp 10bp 20mv>", "other"), "a prompt ends the description")
assert(room.endsListing("", "other") and room.endsListing("<5hp 1mv>", "other") and room.endsListing("x", "comms"))
assert(not room.endsListing("A stormtrooper is standing here.", "other"))
-- Live 2026-12-06: the client's notice at login ("[INFO] MXP version 0.5 detected and enabled.")
-- and the game's own tags ("[WARINFO] ...") are not someone in the room.
assert(room.endsListing("[INFO] MXP version 0.5 detected and enabled.", "other"))
assert(room.endsListing("[WARINFO] No planets are currently up for grabs.", "other"))
assert(not room.endsListing("(Glowing) A training saber lies here.", "other"))
local reference = io.open("docs/reference/lotj-commands.json"):read("*a")
for _, action in ipairs(room.ENTITY_ACTIONS) do
  assert(reference:find('"topic": "' .. action.help .. '"', 1, true), "help topic exists: " .. action.help)
  for word in action.syntax:gmatch("[^/]+") do
    word = word:gsub("^%s+", ""):gsub("%s+$", "")
    assert(reference:find('"' .. word .. '"', 1, true), "syntax from the help: " .. word)
  end
  assert(room.entityCommand(action.id) == action.command)
end
assert(room.entityCommand("quit") == nil)
print("PASS: listing ends and every menu command has a help source")

-- LotJ's real exits block (Mac client, 2026-11-30): "Obvious exits:" then
-- "East  - Enter The Game World" lines, one per exit.
assert(room.isExitsLine("Obvious exits:") and room.isExitsLine("Obvious exits: none"))
local dir, where = room.exitLine("East  - Enter The Game World")
assert(dir == "east" and where == "Enter The Game World")
dir, where = room.exitLine("northwest - Docking Bay 3")
assert(dir == "northwest" and where == "Docking Bay 3")
assert(room.exitLine("Kafrene Graduate Shuttle: Destiny") == nil, "not an exit line")
assert(room.exitLine("Somewhere - not a direction") == nil)
assert(room.exitLine(nil) == nil)
print("PASS: the Obvious exits block and its direction lines")

do -- ROOM-09: arrive and leave lines (live 2026-12-03) and SMAUG's item lines
  local live = {}
  for line in io.lines("tests/fixtures/room-presence/live-2026-12-03.txt") do live[#live + 1] = room.presence(line) end
  assert(live[1].change == "add" and live[1].who == "Dax Morrow")
  assert(live[2].change == "remove" and live[2].who == "Dax Morrow")
  assert(live[3].who == "A Kafrene Denizen" and live[4].change == "remove")
  assert(room.presence("A stormtrooper has arrived.").change == "add")
  assert(room.presence("Kyle drops a datapad.").who == "a datapad")
  assert(room.presence("Kyle gets a datapad.").change == "remove")
  assert(room.presence("The corpse of a womp rat decays into dust.").who == "The corpse of a womp rat")
  assert(room.presence("You leave north.") == nil and room.presence("You drop a datapad.") == nil, "your own moves are not the room's")
  assert(room.presence("Kyle says, 'hello'") == nil and room.presence(nil) == nil)
  assert(room.names("A Kafrene Denizen is standing here.", "A Kafrene Denizen"))
  assert(room.names("A datapad lies here.", "a datapad"), "case and article ignored")
  assert(not room.names("A Kafrene Denizen is standing here.", "A Kafrene"), "a whole name only")
  assert(not room.names("Daxton is here.", "Dax"))
  print("PASS: arrive, leave, drop, get and decay lines name who or what")
end
