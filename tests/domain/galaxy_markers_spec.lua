-- Local galaxy markers (src/domain/galaxy-markers.lua, GAL-01).
local markers = dofile("src/domain/galaxy-markers.lua")
local galaxy = dofile("src/domain/galaxy-systems.lua")

local list, lines = markers.command({}, 'add "Unknown System" -50 75')
assert(#list == 1 and list[1].name == "Unknown System" and list[1].x == -50 and list[1].y == 75)
assert(lines[1] == "marcador adicionado: Unknown System (-50, 75)")
list, lines = markers.command(list, "add Hidden Base 1.5 -2")
assert(#list == 2 and list[1].name == "Hidden Base" and list[1].x == 1.5, "unquoted names; sorted by name")
assert(lines[1] == "marcador adicionado: Hidden Base (1.5, -2)")
list, lines = markers.command(list, ' ADD "unknown system" 3 4 ')
assert(#list == 2 and list[2].name == "unknown system" and list[2].x == 3, "same name (any case) moves the marker")
assert(lines[1]:find("^marcador movido"))

local unchanged
unchanged, lines = markers.command(list, "list")
assert(unchanged == nil and #lines == 2 and lines[1] == "Hidden Base (1.5, -2)" and lines[2] == "unknown system (3, 4)")
for _, bad in ipairs({ "add", "add Name", "add Name x 4", 'add "" 1 2', "add 1 2" }) do
  unchanged, lines = markers.command(list, bad)
  assert(unchanged == nil and lines[1]:find("^uso:"), bad)
end
unchanged, lines = markers.command(list, 'remove "Nowhere"')
assert(unchanged == nil and lines[1] == "marcador não encontrado: Nowhere")
unchanged, lines = markers.command(list, "remove")
assert(unchanged == nil and lines[1] == "marcador não encontrado: ")
list, lines = markers.command(list, 'remove "Hidden Base"')
assert(#list == 1 and lines[1] == "marcador removido: Hidden Base")
list, lines = markers.command(list, "clear")
assert(#list == 0 and lines[1] == "1 marcador removido")
unchanged, lines = markers.command(list, "clear")
assert(unchanged == nil and lines[1] == "nenhum marcador")
unchanged, lines = markers.command({ { name = "A", x = 1, y = 1 }, { name = "B", x = 2, y = 2 } }, "clear")
assert(#unchanged == 0 and lines[1] == "2 marcadores removidos")
unchanged, lines = markers.command(nil, "list")
assert(unchanged == nil and lines[1] == "nenhum marcador")
unchanged, lines = markers.command({}, nil)
assert(unchanged == nil and lines == markers.USAGE and markers.command({}, "help") == nil)

-- Saved data is cleaned on load; remove() serves the map's Delete marker.
local loaded = markers.load({ { name = "Z", x = "1", y = 2 }, { name = 3, x = 1, y = 1 }, "junk", { name = "A", x = 0, y = 0 } })
assert(#loaded == 2 and loaded[1].name == "A" and loaded[2].x == 1)
assert(#markers.load(nil) == 0)
assert(#markers.remove(loaded, "z") == 1 and markers.remove(loaded, "nope") == nil and markers.remove(loaded, nil) == nil)

-- As map points: grey, a route menu and a local Delete marker entry.
local points = galaxy.markers(loaded)
assert(#points == 2 and points[1].manual == true and points[1].color == "#AAAAAA" and points[1].label == "A")
assert(#points[2].menu == 2 and points[2].menu[1].command == "calculate '1 2'")
assert(points[2].menu[2].id == "delete:Z" and points[2].menu[2].command == nil)
assert(#galaxy.markers(nil) == 0)
print("PASS: gmap markers add, move, list, remove and clear without sending anything")
