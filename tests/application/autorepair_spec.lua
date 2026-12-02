-- Autorepair use case (src/application/autorepair.lua, UTIL-04) with recording
-- ports. Not a bottable skill: it runs only while the player is present.
local rules = dofile("src/domain/autorepair.lua")
local Autorepair = dofile("src/application/autorepair.lua")

local function make(options)
  options = options or {}
  local rec = { sends = {}, notes = {}, saved = {}, here = options.here ~= false }
  rec.app = Autorepair.new({ rules = rules,
    send = function(command) rec.sends[#rec.sends + 1] = command; return options.online ~= false end,
    report = function(text) rec.notes[#rec.notes + 1] = text end,
    present = function() return rec.here end,
    load = function() return options.stored end,
    save = function(list) rec.saved[#rec.saved + 1] = list; return true end })
  return rec
end

do -- add, list, start, step through, finish
  local rec = make()
  rec.app.command("add padded vest")
  rec.app.command("add helmet")
  assert(rec.saved[2][2] == "helmet", "the list is saved")
  rec.app.command("list")
  assert(rec.notes[#rec.notes]:find("1. padded vest", 1, true) and rec.notes[#rec.notes]:find("2. helmet", 1, true))
  assert(rec.app.command("start") == true)
  assert(rec.sends[1] == "remove 'padded vest'" and rec.sends[2] == "repairarmor 'padded vest'")
  rec.app.line("Ana waves.")
  assert(#rec.sends == 2)
  rec.app.line("You finish your work and hold up the fully repaired armor.")
  assert(rec.sends[3] == "remove helmet" and rec.sends[4] == "wear 'padded vest'" and rec.sends[5] == "repairarmor helmet")
  rec.app.line("It doesn't look very damaged at all!")
  assert(rec.sends[6] == "wear helmet" and not rec.app.running())
  rec.app.line("You don't have that item!")
  assert(#rec.sends == 6, "nothing after the end")
  print("PASS: autorepair removes, repairs and re-wears each item in turn")
end

do -- only while the player is present; stop; clear; usage
  local rec = make({ stored = { "vest" } })
  rec.here = false
  assert(rec.app.command("start") == false and #rec.sends == 0)
  assert(rec.notes[#rec.notes]:find("AFK", 1, true))
  rec.here = true
  rec.app.command("start")
  rec.here = false
  rec.app.line("You don't have that item!")
  assert(#rec.sends == 2 and not rec.app.running(), "AFK or botting stops it")
  rec.here = true
  rec.app.command("start")
  assert(rec.app.command("stop") == true and not rec.app.running() and rec.app.command("stop") == false)
  rec.app.command("clear")
  assert(#rec.saved[#rec.saved] == 0 and rec.app.command("start") == false)
  assert(rec.notes[#rec.notes]:find("empty", 1, true))
  rec.app.command("list")
  assert(rec.notes[#rec.notes]:find("empty", 1, true))
  rec.app.command("add   ")
  rec.app.command("dance")
  assert(rec.notes[#rec.notes]:find("lotj-repair add", 1, true))
  local offline = make({ stored = { "vest" }, online = false })
  assert(offline.app.command("start") == false and not offline.app.running())
  local junk = make({ stored = "junk" })
  junk.app.command("list")
  assert(junk.notes[1]:find("empty", 1, true))
  print("PASS: autorepair runs only while the player is present")
end
