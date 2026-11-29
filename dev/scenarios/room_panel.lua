-- ROOM-01: Room.Info fills the room panel, the description leaves the
-- terminal and an exit button sends its direction.
return { name = "room panel: name, description and exits", run = function(t)
  t.gmcp("Room.Info", { vnum = 7, name = "Docking Bay 7", exits = { "north", "up" } })
  t.line("Docking Bay 7")
  t.line("Sand drifts across the duracrete.")
  t.line("Exits: north up.")
  local room = t.last("lotj-room-panel", "room").room
  t.eq(room.name, "Docking Bay 7", "room name")
  t.eq(room.description[1], "Sand drifts across the duracrete.", "description")
  t.eq(#room.exits, 2, "exits")
  t.post("lotj-room-panel", "move", { dir = "north" })
  t.eq(t.lastSend(), "north", "exit button")
end }
