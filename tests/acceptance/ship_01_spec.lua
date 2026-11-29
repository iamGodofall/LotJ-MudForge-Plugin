-- SHIP-01 acceptance: the status bar ship row shows shield, hull and energy
-- with numbers, speed and the pilot light while aboard; a partial packet keeps
-- the other values; leaving the ship, disconnecting and reconnecting hide it
-- until the next Ship.Info. Still to check in MudForge: real packets in flight.
local fake_host = dofile("tests/support/fake_host.lua")
local BAR = "lotj-status-bar"

local host = fake_host.new()
host.loadPlugin()
host.gmcp("Ship.Info", { shield = 80, maxShield = 100, hull = 95, maxHull = 100, energy = 60, maxEnergy = 100,
  piloting = true, speed = 75, maxSpeed = 100, posX = 1, posY = 2, posZ = 3 })
local ship = host.last(BAR, "shipVisible")
assert(ship.visible == true and ship.hud.speed == "Sp: 75/100" and ship.hud.piloting == true)
assert(ship.hud.gauges[1].text == "80/100" and ship.hud.gauges[2].pct == 95)

host.gmcp("Ship.Info", { speed = 10, piloting = false })
ship = host.last(BAR, "shipVisible")
assert(ship.hud.speed == "Sp: 10/100" and ship.hud.piloting == false, "flight update")
assert(ship.hud.gauges[3].text == "60/100", "a partial packet keeps the other gauges")

host.gmcp("Ship.Info", {})
assert(host.last(BAR, "shipVisible").visible == false, "leaving the ship hides the row")

host.gmcp("Ship.Info", { hull = 5, maxHull = 9 })
host.session.connected = false
host.env.onDisconnect(host.session.id)
assert(host.last(BAR, "shipVisible").visible == false, "disconnect hides the row")
host.session.connected = true
host.env.onConnect(host.session.id)
assert(host.last(BAR, "shipVisible").visible == false, "reconnect waits for Ship.Info")
host.gmcp("Ship.Info", { energy = 2, maxEnergy = 4 })
ship = host.last(BAR, "shipVisible")
assert(ship.hud.gauges[2].text == "N/A", "nothing from before the reconnect")
assert(ship.hud.gauges[3].pct == 50)
assert(#host.sends == 0, "the HUD is passive")
print("PASS: SHIP-01 ship row in flight, on leaving, disconnect and reconnect")
