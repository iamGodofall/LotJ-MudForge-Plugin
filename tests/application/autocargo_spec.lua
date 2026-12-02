-- Autocargo use case (src/application/autocargo.lua, UTIL-05) over a fake
-- lotj-fly. Not a bot skill: only while the player is present.
local rules = dofile("src/domain/autocargo.lua")
local Autocargo = dofile("src/application/autocargo.lua")

local function make(options)
  options = options or {}
  local rec = { sends = {}, notes = {}, saved = {}, flights = {}, here = true, ship = "Red Five" }
  rec.app = Autocargo.new({ rules = rules,
    flight = { fly = function(planet) rec.flights[#rec.flights + 1] = planet end, ship = function() return rec.ship end },
    send = function(command) rec.sends[#rec.sends + 1] = command; return options.online ~= false end,
    report = function(text) rec.notes[#rec.notes + 1] = text end,
    present = function() return rec.here end,
    load = function() return options.stored end,
    save = function(route) rec.saved[#rec.saved + 1] = route; return true end })
  return rec
end

local ROUTE = { planets = { "Corellia", "Kuat" }, cargo = { "Food", "Ore" }, capacity = 100 }

do -- buy, fly, sell, buy the next, fly back, sell, with profits
  local rec = make({ stored = ROUTE })
  assert(rec.app.command("start") == true and rec.sends[1] == "buycargo 'Red Five' 'Food' 100")
  rec.app.line("You sell 1 units of Food for 1 credits.")
  assert(#rec.sends == 1, "a sale before the purchase is not ours")
  rec.app.line("You purchased 100 units of Food for 2,000 credits.")
  assert(rec.flights[1] == "Kuat")
  rec.app.landed()
  assert(rec.sends[2] == "sellcargo 'Red Five' 'Food' 100")
  rec.app.line("You sell 100 units of Food for 3,500 credits.")
  rec.app.line("Total profit, accounting for purchase price: 1,500. Tax paid: 75.")
  assert(rec.sends[3] == "buycargo 'Red Five' 'Ore' 100")
  rec.app.line("You purchased 100 units of Ore for 1,000 credits.")
  assert(rec.flights[2] == "Corellia", "the last planet goes back to the first")
  rec.app.landed()
  rec.app.landed()
  assert(rec.sends[4] == "sellcargo 'Red Five' 'Ore' 100" and #rec.sends == 4, "one sale per landing")
  rec.app.command("status")
  assert(rec.notes[#rec.notes]:find("Corellia (Food) → Kuat (Ore)", 1, true) and rec.notes[#rec.notes]:find("profit 1500", 1, true))
  assert(rec.app.command("stop") == false and not rec.app.running())
  assert(rec.notes[#rec.notes]:find("tax 75", 1, true))
  print("PASS: autocargo buys, flies, sells and buys around the route")
end

do -- pause and resume; no space; not present; offline
  local rec = make({ stored = ROUTE })
  rec.app.command("start")
  rec.app.command("pause")
  rec.app.line("You purchased 100 units of Food for 2,000 credits.")
  assert(#rec.flights == 0, "paused after the purchase")
  rec.here = false
  rec.app.command("resume")
  assert(#rec.flights == 0)
  rec.here = true
  rec.app.command("resume")
  assert(rec.flights[1] == "Kuat")
  rec.app.command("resume")
  assert(rec.notes[#rec.notes]:find("nothing paused", 1, true))
  rec.app.landed()
  rec.app.line("You don't have any free cargo space to store it in!")
  assert(not rec.app.running())
  rec.app.landed()
  rec.app.line("You sell 1 units of Food for 1 credits.")
  rec.app.command("pause")
  rec.app.command("stop")
  assert(rec.notes[#rec.notes]:find("no run", 1, true))
  rec.here = false
  rec.app.command("start")
  assert(not rec.app.running() and rec.notes[#rec.notes]:find("AFK", 1, true))
  rec.here = true
  rec.app.command("start")
  rec.here = false
  rec.app.line("You purchased 100 units of Food for 2,000 credits.")
  assert(not rec.app.running(), "AFK or botting stops it")
  local offline = make({ stored = ROUTE, online = false })
  assert(offline.app.command("start") == false and not offline.app.running())
  print("PASS: autocargo pauses, resumes and stops")
end

do -- the route setup, saved per world
  local rec = make()
  rec.app.command("planet Corellia")
  rec.app.command("cargo Food")
  rec.app.command("start")
  assert(rec.notes[#rec.notes]:find("capacity", 1, true))
  rec.app.command("capacity lots")
  rec.app.command("capacity 100")
  rec.app.command("planet Kuat")
  rec.app.command("cargo Ore")
  local saved = rec.saved[#rec.saved]
  assert(saved.planets[2] == "Kuat" and saved.cargo[2] == "Ore" and saved.capacity == 100)
  rec.app.command("clear")
  assert(#rec.saved[#rec.saved].planets == 0)
  rec.app.command("dance")
  assert(rec.notes[#rec.notes]:find("use: lotj-cargo", 1, true))
  rec.app.command("status")
  assert(rec.notes[#rec.notes]:find("idle", 1, true))
  local junk = make({ stored = "junk" })
  junk.app.command("status")
  print("PASS: lotj-cargo route setup")
end
