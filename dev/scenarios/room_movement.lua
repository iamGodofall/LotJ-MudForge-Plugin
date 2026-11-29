-- ROOM-04: ship, follow and a refused move reach the room panel; no line is printed.
return { name = "room movement: ship, follow and invalid move", run = function(t)
  t.gmcp("Room.Info", { vnum = 70, name = "Landing Pad", planet = "Tatooine" })
  t.line("You enter a Lambda-class shuttle 'Red Fury'.")
  t.line("You now follow Kyle Katarn.")
  t.line("Alas, you cannot go that way.")
  local room = t.last("lotj-room-panel", "room").room
  t.eq(room.status.ship, "Red Fury", "ship")
  t.eq(room.status.following, "Kyle Katarn", "follow")
  t.eq(room.effect.kind, "invalidMove", "invalid move effect")
  t.eq(#t.sends(), 0, "passive")
end }
