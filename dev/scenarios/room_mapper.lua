-- ROOM-03: a Room.Info room with a string vnum is mapped as a number and the
-- cursor follows it; a text line naming a room never moves the cursor. The
-- harness records the Mapper API calls, so the real map is untouched.
return { name = "ground mapper: Room.Info automap and numeric ids", run = function(t)
  t.gmcp("Room.Info", { vnum = "424242", name = "DEV Docking Bay", planet = "DEV", exits = { north = "O" } })
  local map = t.map()
  t.check(map.rooms[424242] ~= nil, "room mapped under its numeric id")
  t.eq(map.here, 424242, "cursor")
  t.line("You enter DEV Docking Bay.")
  t.eq(map.here, 424242, "text never moves the cursor")
  t.eq(#t.sends(), 0, "automapping is passive")
end }
