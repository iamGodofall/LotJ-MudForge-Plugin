-- GMCP log (src/domain/gmcp-log.lua): counts and the last packet per package.
local Log = dofile("src/domain/gmcp-log.lua")

do
  local log = Log.new(function() return "12:00:01" end)
  assert(log.lines()[1]:find("no GMCP"), "nothing yet")
  log.seen("Ship.Info", { hull = 5, name = "ZF01", nested = { a = { b = { c = { d = 1 } } } } })
  log.seen("Room.Info", { vnum = 465, exits = { "north" } })
  log.seen("Ship.Info", {})
  local lines = log.lines()
  assert(#lines == 2 and lines[1] == "Ship.Info ×2 @12:00:01: {}", "the last packet, even empty")
  assert(lines[2]:find('^Room.Info ×1 @12:00:01: {exits={1="north"} vnum=465}'))
  assert(Log.show({ hull = 5, name = "ZF01", nested = { a = { b = { c = { d = 1 } } } } }, 0):find("{…}"), "deep tables are cut")
  local plain = Log.new()
  plain.seen("Char.Vitals", 7)
  assert(plain.lines()[1] == "Char.Vitals ×1: 7")
  print("PASS: the GMCP log keeps counts and the last packet per package")
end
