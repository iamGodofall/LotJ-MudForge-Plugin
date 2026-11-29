-- Galaxy systems (src/domain/galaxy-systems.lua, GAL-02/03).
local galaxy = dofile("src/domain/galaxy-systems.lua")

-- Galaxy.Systems: system name -> { x, y, <planet> = { government } } (upstream galaxy-map.lua).
local list = galaxy.parse({
  ["Corellian System"] = { x = 23, y = 3, Corellia = { government = "The Galactic Empire" },
    Drall = { government = "A Neutral Government" } },
  ["Corusca Sector"] = { x = "0", y = "0", Coruscant = { government = "The New Republic" } },
  ["Deep Space"] = { x = 4, y = -6 },
  ["Imm Hideout"] = { x = 900, y = 0, Hideout = { government = "Imms" } },
  ["Broken"] = { x = "far", y = 1 },
  ["Not a table"] = 7,
})
assert(#list == 3, "out-of-bounds, non-numeric and malformed systems are dropped")
assert(list[1].name == "Corellian System" and list[2].name == "Corusca Sector" and list[3].name == "Deep Space",
  "sorted by system name")
local corellia, coruscant, deep = list[1], list[2], list[3]
assert(corellia.label == "Corellia" and corellia.government == "The Galactic Empire", "first planet names the system")
assert(#corellia.planets == 2 and corellia.planets[1] == "Corellia" and corellia.planets[2] == "Drall")
assert(coruscant.x == 0 and coruscant.y == 0, "numeric strings become numbers")
assert(deep.label == "Deep", "no planets: first word of the system name, as upstream")
assert(deep.government == galaxy.NEUTRAL and deep.color == "#AAAAAA" and #deep.planets == 0)
assert(corellia.color == "#56B4E9" and coruscant.color == "#009E73", "governments coloured in name order")

-- GAL-03 menu: calculate the system, showplanet info/resources/ai per planet.
local menu = corellia.menu
assert(#menu == 7)
assert(menu[1].id == "calc:Corellian System" and menu[1].command == "calculate '23 3'" and menu[1].text == "Calculate route")
assert(menu[2].command == 'showplanet "Corellia"' and menu[2].text == "Corellia · info")
assert(menu[3].command == 'showplanet "Corellia" resources' and menu[4].command == 'showplanet "Corellia" ai')
assert(menu[5].id == "info:Drall" and menu[7].id == "ai:Drall")
assert(#deep.menu == 1 and deep.menu[1].command == "calculate '4 -6'")

assert(#galaxy.parse(nil) == 0 and #galaxy.parse("x") == 0 and #galaxy.parse({}) == 0)

-- More governments than colours: the palette repeats.
local many = {}
for i = 1, 8 do many["S" .. i] = { x = i, y = i, ["P" .. i] = { government = "Gov " .. i } } end
local cycled = galaxy.parse(many)
assert(cycled[7].color == cycled[1].color and cycled[8].color == cycled[2].color)

-- A planet name with a double quote cannot break out of the showplanet argument.
local odd = galaxy.parse({ Odd = { x = 1, y = 2, ['Q"x'] = { government = "G" } } })[1]
assert(odd.menu[2].command == 'showplanet "Qx"')

-- Fallback before Galaxy.Systems arrives: the public catalogue in the same shape.
local public = galaxy.catalogue({
  { name = "Hutt Space", label = "Hutt Space", x = 43, y = -15, planets = "Nar Shaddaa, Nal Hutta" },
  { name = "Eeropha System", label = "Eeropha", x = 39, y = 30 },
})
assert(#public == 2 and public[2].name == "Hutt Space" and public[2].label == "Hutt Space", "sorted by name")
assert(public[2].planets[1] == "Nar Shaddaa" and public[2].planets[2] == "Nal Hutta" and #public[2].menu == 7)
assert(public[2].government == nil and public[2].color == "#AAAAAA" and #public[1].planets == 0)
assert(#galaxy.catalogue(nil) == 0)

print("PASS: galaxy systems parse Galaxy.Systems with government colours and route menus")
