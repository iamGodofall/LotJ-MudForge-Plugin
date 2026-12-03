-- Holomap window wired in src/lotj.lua through the fake host (HOLOMAP):
-- starter import on map load, Room.Info through the ground map's listener,
-- click walk through the ground mapper, the MAPA key and lotj-map native.
local fake_host = dofile("tests/support/fake_host.lua")
local starter = dofile("src/domain/starter-map.lua")

do -- a hidden kit window; the starter map merges on the map's first load
  local host = fake_host.new()
  host.loadPlugin()
  local widget = assert(host.widgets["lotj-holomap"], "the holomap window exists")
  assert(widget.visible == false and widget.properties.content:find("holo-view", 1, true)
    and widget.properties.content:find("window.LotjGfx", 1, true), "the 3D map (three.js through LotjGfx)")
  local look = widget.config.appearance
  assert(look.showTitleBar == false and look.movable == false and look.resizable == true,
    "a floating window: no native drag (it docks), resizable")
  assert(widget.config.size.height == 360, "no title bar, no 30 px padding")
  assert(widget.properties.content:find("--hull-1:#8d8778", 1, true), "neutral console frame")
  local moves = {}
  host.env.moveWidget = function(id, x, y) moves[#moves + 1] = { id, x, y } end
  local x0 = widget.config.position.x
  host.post("lotj-holomap", "grip", { dx = 15, dy = -4 })
  assert(#moves == 1 and moves[1][1] == "lotj-holomap" and moves[1][2] == x0 + 15, "our head grip moves it")
  local listeners = 0
  for _, call in ipairs(host.calls) do
    if call[1] == "onGMCPUpdate" and call[2] == "Room.Info" then listeners = listeners + 1 end
  end
  assert(listeners == 1, "no second Room.Info listener")
  host.mapReadyAll()
  local import = assert(host.map.imports[1], "an empty map gets the starter map")
  assert(import.options.merge == true and import.json == "json#1")
  assert(#host.encoded[1].rooms == #starter.rooms)
  import.done({ success = true, roomsAdded = 173 })
  local printed = false
  for _, call in ipairs(host.calls) do
    if call[1] == "print" and tostring(call[2]):find("starter map: 173 rooms added", 1, true) then printed = true end
  end
  assert(printed, "the player is told")
  print("PASS: the starter map merges on the first map load")
end

do -- the map already has the starter rooms: no import
  local host = fake_host.new()
  for _, room in ipairs(starter.rooms) do
    host.map.rooms[room.num] = { num = room.num, name = room.name, area = room.zone, x = room.x, y = room.y,
      z = room.z, exits = room.exits }
  end
  host.map.symbols[404] = "H"
  host.loadPlugin()
  host.mapReadyAll()
  assert(#host.map.imports == 0)
  host.gmcp("Room.Info", { vnum = 404, name = "The Central Concourse", planet = "Kafrene", exits = { north = "O" } })
  local view = host.last("lotj-holomap", "view").view
  assert(view.area == "Ring of Kafrene" and view.current == 404 and view.floor == 0)
  local here
  for _, node in ipairs(view.nodes) do if node.num == 404 then here = node end end
  assert(here and here.symbol == "H" and here.color == "#D55E00")
  host.post("lotj-holomap", "ready", {})
  assert(host.last("lotj-holomap", "legend").legend[1].symbol == "H")
  assert(host.last("lotj-holomap", "view").view.current == 404, "ready redraws the last view")
  host.post("lotj-holomap", "floor", { z = 1 })
  assert(host.last("lotj-holomap", "view").view.floor == 1)
  host.post("lotj-holomap", "walk", { vnum = 405 })
  assert(host.map.walks[1].vnum == 405, "walkTo through the ground mapper")
  host.mapUpdate({ kind = "rooms-saved" })
  assert(host.last("lotj-holomap", "view").view.floor == 0, "a map update redraws the player's floor")
  print("PASS: Room.Info, floors, walk and map updates reach the holomap")
end

do -- MAPA opens the holomap; lotj-map native opens MudForge's map
  local host = fake_host.new()
  host.loadPlugin()
  host.post("lotj-launcher", "open", { id = "map" })
  assert(host.widgets["lotj-holomap"].visible == true)
  assert(host.widgets["lotj-ground-map"].visible == false)
  host.commands["lotj-map"](" native ")
  assert(host.widgets["lotj-ground-map"].visible == true)
  host.widgets["lotj-holomap"].visible = false
  host.commands["lotj-map"]("")
  assert(host.widgets["lotj-holomap"].visible == true)
  print("PASS: MAPA and lotj-map open the holomap; lotj-map native the ground map")
end

do -- before the map loads the port reads nothing (guide §11.5 rule 1)
  local host = fake_host.new()
  host.map.rooms[1] = { area = "A", x = 0, y = 0, z = 0 }
  host.map.symbols[1] = "H"
  host.loadPlugin()
  local port = host.env.loadModule("src/adapters/ui/lotj-holomap.lua").port
  assert(port.exists(1) == false and port.room(1) == nil and #port.areaRooms("A") == 0 and port.symbol(1) == nil)
  print("PASS: the map port waits for the map")
end
