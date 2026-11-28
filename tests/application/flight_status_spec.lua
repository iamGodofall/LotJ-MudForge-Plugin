-- Flight status use case (src/application/flight-status.lua, NAV-04..07) with recording ports.
local events = dofile("src/domain/flight-events.lua")
local Flight = dofile("src/application/flight-status.lua")

local function make(options)
  options = options or {}
  local rec = { scans = 0, sends = {}, published = {}, tabs = {}, timers = {} }
  local switches = { auto_radar = options.radar ~= false, auto_tabs = options.tabs ~= false }
  rec.app = Flight.new({
    events = events,
    setting = function(key) return switches[key] end,
    scan = function() rec.scans = rec.scans + 1 end,
    send = function(command) rec.sends[#rec.sends + 1] = command; return options.online ~= false end,
    schedule = function(ms, callback)
      if options.noTimers then return nil end
      local timer = { ms = ms, callback = callback }
      rec.timers[#rec.timers + 1] = timer
      return function() timer.cancelled = true end
    end,
    publish = function(state) rec.published[#rec.published + 1] = state end,
    tab = function(name) rec.tabs[#rec.tabs + 1] = name end,
  })
  return rec
end

do -- NAV-04 and NAV-06
  local rec = make()
  assert(rec.app.readLine("The ship leaves the platform far behind as it flies into space.") == true)
  assert(rec.scans == 1 and rec.tabs[1] == "system", "launch: one radar and the System tab")
  rec.app.readLine("Hyperjump complete.")
  assert(rec.scans == 2 and #rec.tabs == 1, "hyperjump: one radar, no tab change")
  rec.app.readLine("You exit the ship.")
  assert(rec.tabs[2] == "map" and rec.scans == 2)
  assert(rec.app.readLine("You say 'hi'") == false and #rec.published == 3)
  local off = make({ radar = false, tabs = false })
  off.app.readLine("The ship leaves the platform far behind as it completes its inaugural launch.")
  off.app.readLine("You exit the ship.")
  assert(off.scans == 0 and #off.tabs == 0, "both switches can be turned off")
  print("PASS: auto radar and tab switching follow the settings")
end

do -- NAV-05
  local rec = make()
  assert(rec.app.hyper() == false and #rec.sends == 0, "HYPER is dark until the game says it is ready")
  rec.app.readLine("[Status]: Hyperspace calculations have been completed.")
  assert(rec.published[1].hyperReady == true and rec.app.snapshot().hyperReady)
  assert(rec.app.hyper() == true and rec.sends[1] == "hyper")
  assert(rec.app.snapshot().hyperReady, "still ready until the jump completes")
  rec.app.readLine("Hyperjump complete.")
  assert(rec.app.snapshot().hyperReady == false and rec.app.hyper() == false)
  rec.app.readLine("[Status]: Hyperspace calculations have been completed.")
  rec.app.readLine("The ship leaves the platform far behind as it flies into space.")
  assert(rec.app.snapshot().hyperReady == false, "a new launch needs a new calculation")
  rec.app.readLine("[Status]: Hyperspace calculations have been completed.")
  rec.app.readLine("You exit the ship.")
  assert(rec.app.snapshot().hyperReady == false)
  local offline = make({ online = false })
  offline.app.readLine("[Status]: Hyperspace calculations have been completed.")
  assert(offline.app.hyper() == false and offline.sends[1] == "hyper")
  print("PASS: HYPER arms on the calculation line and sends hyper")
end

do -- NAV-07
  local rec = make()
  rec.app.readLine("A burst of chaff is released from the ship.")
  assert(rec.app.snapshot().chaff and rec.timers[1].ms == Flight.CHAFF_MS)
  rec.app.readLine("A burst of chaff is released from the ship.")
  assert(rec.timers[1].cancelled and #rec.timers == 2, "a new burst restarts the 20 s fallback")
  rec.app.readLine("The chaff has cleared, leaving the ship vulnerable again.")
  assert(rec.app.snapshot().chaff == false and rec.timers[2].cancelled)
  rec.app.readLine("A burst of chaff is released from the ship.")
  rec.timers[3].callback()
  assert(rec.app.snapshot().chaff == false and rec.published[#rec.published].chaff == false, "missed clear line: off after 20 s")
  rec.app.readLine("The chaff has cleared, leaving the ship vulnerable again.")
  rec.app.readLine("A burst of chaff is released from the ship.")
  rec.app.readLine("You exit the ship.")
  assert(rec.app.snapshot().chaff == false and rec.timers[4].cancelled)
  local noTimers = make({ noTimers = true })
  noTimers.app.readLine("A burst of chaff is released from the ship.")
  assert(noTimers.app.snapshot().chaff, "without timers chaff waits for the clear line")
  noTimers.app.readLine("[Status]: Hyperspace calculations have been completed.")
  noTimers.app.reset()
  assert(noTimers.published[#noTimers.published].chaff == false and noTimers.published[#noTimers.published].hyperReady == false)
  noTimers.app.refresh()
  assert(#noTimers.published == 4)
  print("PASS: chaff lights until cleared or 20 s; reset clears everything")
end
