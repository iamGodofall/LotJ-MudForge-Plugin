-- ROOM-02: lines under the exits line become the room's entities; a menu
-- choice prefills a command and sends nothing.
return { name = "room entities: listing and right-click menu", run = function(t)
  t.gmcp("Room.Info", { vnum = 8, name = "Cantina", exits = { "north" } })
  t.line("Cantina")
  t.line("Smoke hangs over the bar.")
  t.line("Exits: north.")
  t.line("A Bith musician is standing here.")
  t.line("<20hp 10bp 20mv>")
  local room = t.last("lotj-room-panel", "room").room
  t.eq(#room.entities, 1, "entities")
  t.eq(room.entities[1], "A Bith musician is standing here.", "entity line")
  local before = #t.sends()
  t.menu("lotj-room-panel", "look:1")
  t.eq(#t.sends(), before, "the menu prefills, never sends")
end }
