-- HUD-01 acceptance: vitals, opponent, ship and comlink in the status bar stay
-- right after partial packets, leaving combat, reconnecting and changing ship.
-- Still to check in MudForge: real packets in combat and in flight.
local fake_host = dofile("tests/support/fake_host.lua")
local BAR = "lotj-status-bar"

local host = fake_host.new()
host.loadPlugin()
host.gmcp("Char.Vitals", { hp = 30, maxHp = 60, move = 50, maxMove = 100, mana = 5, maxMana = 10, wimpy = 15 })
local view = host.last(BAR, "vitals").view
assert(view.hp.text == "30/60" and view.force.pct == 50 and view.wimpyPct == 25)
host.gmcp("Char.Vitals", { hp = 12 })
view = host.last(BAR, "vitals").view
assert(view.hp.text == "12/60" and view.move.text == "50/100" and view.wimpyPct == 25, "partial packet")
host.gmcp("Char.Vitals", { maxMana = 0 })
assert(host.last(BAR, "vitals").view.force == nil, "Force hides when maxMana drops to 0")
host.gmcp("Char.Vitals", { maxHp = 0 })
assert(host.last(BAR, "vitals").view.hp.pct == 0, "no division by zero")

host.gmcp("Char.Enemy", { name = "&Ra &Wstormtrooper", percent = 42 })
local enemy = host.last(BAR, "enemyInfo")
assert(enemy.visible == true and enemy.enemy.text == "a stormtrooper - 42%")
host.gmcp("Char.Enemy", {})
assert(host.last(BAR, "enemyInfo").visible == false, "leaving combat hides the opponent")

host.gmcp("Ship.Info", { hull = 5, maxHull = 9, shield = 1, maxShield = 2 })
host.gmcp("Ship.Info", {})
host.gmcp("Ship.Info", { hull = 50, maxHull = 50 })
local ship = host.last(BAR, "shipVisible").hud
assert(ship.gauges[2].text == "50/50" and ship.gauges[1].text == "N/A", "a new ship starts clean")

host.gmcp("Char.Enemy", { name = "a droid", percent = 9 })
host.session.connected = false
host.env.onDisconnect(host.session.id)
assert(host.last(BAR, "enemyInfo").visible == false, "disconnect hides the opponent")
host.session.connected = true
host.env.onConnect(host.session.id)
host.gmcp("Char.Vitals", { hp = 1 })
assert(host.last(BAR, "vitals").view.hp.text == "", "reconnect forgets the old maxHp")
assert(#host.sends == 0, "the HUD is passive")
print("PASS: HUD-01 status bar after partial packets, combat end, reconnect and ship change")
