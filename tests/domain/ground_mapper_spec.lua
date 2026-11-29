-- Pure domain spec for the ground automapper (ROOM-03, src/domain/ground-mapper.lua).
local mapper = dofile("src/domain/ground-mapper.lua")

assert(mapper.dir("n").long == "north" and mapper.dir(" North ").short == "n" and mapper.dir("say hi") == nil)
assert(mapper.dir(nil) == nil and mapper.dir("u").dz == 1 and mapper.dir("n").dy == -1, "MudForge: north is y - 1")
print("PASS: directions follow upstream dirs with MudForge offsets")

-- Regression for the string vs number bug: Room.Info vnums can be strings.
assert(mapper.vnum("4210") == 4210 and mapper.vnum(4210) == 4210)
assert(mapper.vnum("Docking Bay") == nil and mapper.vnum("12.5") == nil and mapper.vnum(0) == nil and mapper.vnum(nil) == nil)
print("PASS: vnums become numbers; names and junk never do")

local open, closed = mapper.exits({ north = "O", east = "C", bogus = "O" })
assert(open.n and open.e and not open.bogus and closed.e and not closed.n, "upstream: state C is a closed door")
open = mapper.exits({ "south", "up" })
assert(open.s and open.u)
assert(next((mapper.exits(nil))) == nil)
print("PASS: exits read as dir → state or as a list")

local first = mapper.plan({ vnum = "100", name = "Pad", planet = "Tatooine", exits = { north = "O", east = "C" } })
assert(first.vnum == 100 and first.area == "Tatooine" and first.x == 0 and first.y == 0 and first.z == 0)
assert(table.concat(first.stubs, ",") == "n,e" and table.concat(first.doors, ",") == "e" and first.link == nil)
assert(mapper.plan({ name = "No vnum" }) == nil)
print("PASS: the first room sits at 0,0,0 with stubs and doors")

local last = { vnum = 100, x = 0, y = 0, z = 0, area = "Tatooine", stubs = { "n", "e" } }
local north = mapper.plan({ vnum = 101, name = "Street", planet = "Tatooine", exits = { "south" } }, last, mapper.dir("north"))
assert(north.x == 0 and north.y == -1 and north.link.from == 100 and north.link.dir == "n" and north.link.back == "s")
local oneWay = mapper.plan({ vnum = 102, planet = "Tatooine", exits = {} }, last, mapper.dir("e"))
assert(oneWay.x == 1 and oneWay.link.back == nil, "no return stub: only the exit we took")
print("PASS: a move places the room one step away and links it")

local guessed = mapper.plan({ vnum = 103, planet = "Tatooine", exits = { "west" } }, last, nil)
assert(guessed.x == 1 and guessed.y == 0 and guessed.link == nil, "matching stubs: last e ↔ here w")
local fallback = mapper.plan({ vnum = 104, planet = "Tatooine", exits = {} }, last, nil)
assert(fallback.x == -1 and fallback.y == 0, "upstream fallback n,e,w…: n and e are stubs, so west")
local elsewhere = mapper.plan({ vnum = 105, planet = "Coruscant" }, last, mapper.dir("n"))
assert(elsewhere.x == 0 and elsewhere.y == 0 and elsewhere.link == nil, "another planet starts its own area")
local aboard = mapper.plan({ vnum = 106 }, nil, nil, "Red Fury")
assert(aboard.area == "Red Fury", "aboard: the ship's name is the area")
assert(mapper.plan({ vnum = 107 }).area == "")
print("PASS: stubs, fallback and areas follow upstream processCurrentRoom")

local n, s, e = mapper.dir("n"), mapper.dir("s"), mapper.dir("e")
local move, rest, trusted = mapper.settleMove({ n, e }, { s = true })
assert(move == n and #rest == 1 and trusted)
move, rest, trusted = mapper.settleMove({ n, e }, { w = true })
assert(move == e and #rest == 0 and trusted == false, "a later move with a way back wins")
move, rest, trusted = mapper.settleMove({ n, e }, {})
assert(move == n and trusted, "nothing better: keep the first")
move = mapper.settleMove({}, {})
assert(move == nil)
assert(mapper.settleMove({ s }, {}) == s)
print("PASS: queued moves settle like upstream")
