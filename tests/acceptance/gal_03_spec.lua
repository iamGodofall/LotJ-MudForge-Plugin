-- GAL-03 acceptance: right-click on a system -> calculate 'X Y' and
-- showplanet "P" (+ resources, ai), one command per choice.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
local NAV = "lotj-scrapper-cockpit"
host.post(NAV, "ready", {})
host.gmcp("Galaxy.Systems", { ["Kuat Sector"] = { x = 5, y = -5, Kuat = { government = "The Empire" } } })
local menu = host.last(NAV, "galaxy").systems[1].menu
assert(#menu == 4 and menu[1].text == "Calculate route")
local choose = assert(host.events[NAV].menuselect)
for _, id in ipairs({ "calc:Kuat Sector", "info:Kuat", "res:Kuat", "ai:Kuat", "unknown" }) do choose({ id = id }) end
assert(#host.sends == 4)
assert(host.sends[1] == "calculate '5 -5'" and host.sends[2] == 'showplanet "Kuat"')
assert(host.sends[3] == 'showplanet "Kuat" resources' and host.sends[4] == 'showplanet "Kuat" ai')
print("PASS: GAL-03 calculate and showplanet from the system menu")
