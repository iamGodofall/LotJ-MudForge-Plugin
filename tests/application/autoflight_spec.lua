-- Autoflight use case (src/application/autoflight.lua, NAV-11) with recording
-- ports. Flying is not a bot skill: only while the player is present.
local rules = dofile("src/domain/autoflight.lua")
local Autoflight = dofile("src/application/autoflight.lua")

local function make(options)
  options = options or {}
  local rec = { sends = {}, notes = {}, saved = {}, timers = {}, here = true, landings = 0 }
  rec.app = Autoflight.new({ rules = rules,
    send = function(command) rec.sends[#rec.sends + 1] = command; return options.online ~= false end,
    report = function(text) rec.notes[#rec.notes + 1] = text end,
    present = function() return rec.here end,
    schedule = function(ms, callback)
      if options.noTimers then return nil end
      local timer = { ms = ms, callback = callback }
      rec.timers[#rec.timers + 1] = timer
      return function() timer.cancelled = true end
    end,
    load = function() return options.stored end,
    save = function(config) rec.saved[#rec.saved + 1] = config; return true end })
  rec.app.onLanded(function() rec.landings = rec.landings + 1 end)
  function rec.fire(ms)
    for i = #rec.timers, 1, -1 do
      local timer = rec.timers[i]
      if timer.ms == ms and not timer.cancelled and not timer.fired then timer.fired = true; return timer.callback() end
    end
    error("no timer " .. ms)
  end
  function rec.feed(lines)
    local hidden = {}
    for i, line in ipairs(lines) do hidden[i] = rec.app.line(line) == true end
    return hidden
  end
  function rec.since(n) local out = {}; for i = n + 1, #rec.sends do out[#out + 1] = rec.sends[i] end; return table.concat(out, ";") end
  return rec
end

local STORED = { ship = "Red Five", enter = { "n" }, exit = { "s" }, pad = 2 }

do -- a whole flight: board, launch, showplanet, calculate, hyper, course, land, disembark
  local rec = make({ stored = STORED })
  assert(rec.app.command("Corellia") == true and rec.sends[1] == 'open "Red Five"')
  rec.feed({ "You open the hatch on the X-Wing 'Red Five'." })
  assert(rec.since(1) == 'refuel "Red Five" full;enter "Red Five";close;n;autopilot off;pilot;launch;autorecharge on')
  local n = #rec.sends
  rec.feed({ "It's already open!" })
  assert(#rec.sends == n, "boarding happens once")
  rec.feed({ "The ship leaves the platform far behind as it flies into space." })
  assert(rec.sends[n + 1] == 'showplanet "Corellia"')
  local hidden = rec.feed({ "You use the datapad to lookup the information.", "Starsystem: Corellia system",
    "Coordinates: 10 -20 30", "Population: lots", "Use 'SHOWPLANET <planet> NEWS' for current events.", "Ana waves." })
  assert(hidden[1] and hidden[2] and hidden[3] and hidden[4] and hidden[5] and not hidden[6], "the lookup stays off the RP LOG")
  assert(rec.sends[n + 2] == 'calculate "Corellia" 10 -20 530')
  rec.feed({ "You are too close to Corellia to make the jump to lightspeed!" })
  rec.fire(rules.HYPER_RETRY_MS)
  assert(rec.sends[n + 3] == "hyper", "retried after the wait")
  rec.feed({ "[Status]: Hyperspace calculations have been completed." })
  assert(rec.sends[n + 4] == "hyper")
  rec.feed({ "The ship lurches slightly as it comes out of hyperspace." })
  assert(rec.sends[n + 5] == 'course "Corellia"')
  rec.feed({ "You begin orbiting Corellia.", })
  assert(rec.sends[n + 6] == 'land "Corellia"', "asks for the pads")
  rec.feed({ "Possible choices for Corellia:", "Coronet City (Max: Freighter)", "Treasure Ship Row (All Sizes)" })
  rec.fire(rules.PADS_MS)
  assert(rec.sends[n + 7] == 'land "Corellia" Treasure Ship Row', "pad 2 of the list")
  rec.feed({ "Restricted Landing pad. Limited to clans members and ships only." })
  assert(rec.sends[n + 8] == 'land "Corellia" Coronet City', "restricted: the next pad, wrapping")
  rec.feed({ "Landing sequence complete." })
  assert(rec.since(n + 8) == "autopilot on;s;open;leave;close Red Five;refuel 'Red Five' full")
  assert(not rec.app.running() and rec.landings == 1)
  print("PASS: autoflight flies from the pad to another planet's pad")
end

do -- setup commands, saved per world
  local rec = make()
  assert(rec.app.command("Corellia") == false and rec.notes[#rec.notes]:find("lotj-fly ship", 1, true))
  rec.app.command("ship Red Five")
  rec.app.command("enter n u")
  assert(rec.app.command("Corellia") == false and rec.notes[#rec.notes]:find("lotj-fly exit", 1, true))
  rec.app.command("exit none")
  rec.app.command("pad 3")
  local saved = rec.saved[#rec.saved]
  assert(saved.ship == "Red Five" and saved.enter[2] == "u" and #saved.exit == 0 and saved.pad == 3)
  rec.app.command("status")
  assert(rec.notes[#rec.notes]:find("Red Five", 1, true) and rec.notes[#rec.notes]:find("idle", 1, true))
  rec.app.command("pad x")
  rec.app.command("")
  assert(rec.notes[#rec.notes]:find("use: lotj-fly", 1, true))
  assert(rec.app.ship() == "Red Five")
  rec.app.command("clear")
  assert(rec.saved[#rec.saved].ship == nil and rec.app.ship() == nil)
  print("PASS: lotj-fly ship / enter / exit / pad / status / clear")
end

do -- aborts: no ship, wrong code, no fuel, stop, not present, offline
  local rec = make({ stored = STORED })
  rec.app.command("Corellia")
  rec.feed({ "I see no Red Five here." })
  assert(not rec.app.running())
  rec.app.command("Corellia")
  rec.feed({ "The hatch display flicks on: 'Invalid access attempt'" })
  assert(not rec.app.running())
  rec.app.command("Corellia")
  rec.feed({ "It's already open!", "Warning - Not enough fuel to complete the jump to hyperspace!" })
  assert(not rec.app.running() and rec.sends[#rec.sends] == "calc stop")
  rec.app.command("Corellia")
  assert(rec.app.command("stop") == true and not rec.app.running() and rec.app.command("stop") == false)
  rec.here = false
  assert(rec.app.command("Corellia") == false and rec.notes[#rec.notes]:find("AFK", 1, true))
  rec.here = true
  rec.app.command("Corellia")
  rec.here = false
  local n = #rec.sends
  rec.feed({ "It's already open!" })
  assert(#rec.sends == n and not rec.app.running(), "AFK or botting mid-flight stops it")
  rec.here = true
  rec.feed({ "Landing sequence complete." })
  assert(#rec.sends == n, "nothing when idle")
  local offline = make({ stored = STORED, online = false })
  assert(offline.app.command("Corellia") == false and not offline.app.running())
  local junk = make({ stored = "junk" })
  junk.app.command("status")
  assert(junk.notes[1]:find("no ship", 1, true))
  print("PASS: autoflight stops on every upstream failure and when the player leaves")
end

do -- no timers: the pad list cannot wait, so the first land picks the pad from the land answer
  local rec = make({ stored = STORED, noTimers = true })
  rec.app.command("Corellia")
  rec.feed({ "It's already open!", "You begin orbiting Corellia." })
  assert(rec.sends[#rec.sends] == 'land "Corellia"')
  rec.feed({ "Possible choices for Corellia:", "Coronet City (Max: Freighter)" })
  rec.feed({ "Restricted Landing pad. Limited to clans members and ships only." })
  assert(rec.sends[#rec.sends] == 'land "Corellia" Coronet City')
  rec.feed({ "You are too close to Corellia to make the jump to lightspeed!" })
  print("PASS: autoflight without timers still lands")
end
