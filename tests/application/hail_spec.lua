-- HAIL screen use case (ROOM-06, src/application/hail.lua) with recording ports.
local rules = dofile("src/domain/hail.lua")
local Hail = dofile("src/application/hail.lua")

local function make(online, timers)
  local rec = { sends = {}, views = {}, timers = {} }
  rec.app = Hail.new({ rules = rules,
    send = function(command) rec.sends[#rec.sends + 1] = command; return online ~= false end,
    publish = function(view) rec.views[#rec.views + 1] = view end,
    isPrompt = function(line) return line:match("^Health:") ~= nil end,
    schedule = timers ~= false and function(ms, fn) rec.timers[#rec.timers + 1] = fn; return function() rec.cancelled = true end end or nil,
  })
  return rec
end
local function last(rec) return rec.views[#rec.views] end

do -- a bare hail (key or typed) opens the screen; its answer leaves the RP LOG
  local rec = make()
  assert(rec.app.view().open == false)
  assert(rec.app.line("You may hail to:") == false, "no capture before a hail")
  assert(rec.app.command("hail library") == false and rec.app.command(nil) == false)
  assert(rec.app.command("hail") == true)
  assert(last(rec).open == true and last(rec).loading == true and #rec.sends == 0, "the command was already sent")
  assert(rec.app.line("") == true and rec.app.line(" LIBRARY  - Takes you to a nearby library.") == true)
  assert(rec.app.line(" HOTEL    - Takes you to a nearby hotel, to quit in.") == true)
  assert(rec.app.line("Health: 100%  Movement: 100%") == false, "the prompt stays in the RP LOG")
  assert(rec.cancelled and last(rec).loading == false)
  local places = last(rec).places
  assert(#places == 2 and places[1].name == "Library" and places[2].note == "Takes you to a nearby hotel, to quit in.")
  assert(rec.app.line("Next line") == false, "the capture ended")
  -- a click sends hail <place> and closes the screen
  assert(rec.app.go(2) == true and rec.sends[1] == "hail hotel" and last(rec).open == false)
  assert(rec.app.go(9) == false and rec.app.go("x") == false)
  print("PASS: HAIL lists the destinations in its own screen; a click hails there")
end

do -- the timer ends a capture without a prompt; a refusal shows as a note
  local rec = make()
  rec.app.command("HAIL")
  rec.app.line("You must be outside to hail a taxi.")
  rec.timers[1]()
  assert(last(rec).loading == false and #last(rec).places == 0 and last(rec).notes[1]:match("outside"))
  rec.app.close()
  assert(last(rec).open == false)
  print("PASS: a refusal stays readable in the HAIL screen")
end

do -- refresh sends hail again; offline nothing opens; long answers are cut
  local rec = make()
  assert(rec.app.open() == true and rec.sends[1] == "hail" and last(rec).loading == true)
  for i = 1, 70 do rec.app.line("Place" .. i) end
  assert(last(rec).loading == false and #last(rec).places == 60, #last(rec).places)
  rec.app.command("hail")
  rec.app.command("hail")
  assert(rec.cancelled, "a second hail restarts the capture")
  local offline = make(false, false)
  assert(offline.app.open() == false and offline.app.view().open == false)
  offline.app.command("hail")
  offline.app.line("Library")
  offline.app.line("Health: 1%")
  assert(offline.app.go(1) == false, "offline the click sends nothing")
  print("PASS: REFRESH hails again; offline nothing is sent")
end

do -- ROOM-06 live: the boxed list has no closing line; the first other line ends it
  local rec = make()
  rec.app.command("hail")
  assert(rec.app.line("[*] Available Destinations [*]") == true and rec.app.line("[----------------------------]") == true)
  assert(rec.app.line("[*] Concourse              [*]") == true)
  assert(rec.app.line("(OOC) Kyle: anyone around?") == false, "unrelated traffic stays in the RP LOG")
  assert(rec.cancelled and last(rec).loading == false and #last(rec).places == 1 and last(rec).places[1].name == "Concourse")
  assert(rec.app.line("[*] Hotel                  [*]") == false, "the capture ended")
  print("PASS: a live boxed list ends at its first other line")
end
