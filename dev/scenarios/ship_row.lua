-- SHIP-01: Ship.Info shows the ship row with numbers, speed and the pilot
-- light; a partial packet keeps the rest; an empty packet hides the row.
return { name = "status bar: ship row follows Ship.Info", run = function(t)
  t.gmcp("Ship.Info", { shield = 80, maxShield = 100, hull = 5, maxHull = 9, energy = 60, maxEnergy = 100,
    piloting = true, speed = 75, maxSpeed = 100, posX = 1, posY = 2, posZ = 3 })
  local ship = t.last("lotj-status-bar", "shipVisible")
  t.check(ship and ship.visible == true, "ship row should be visible")
  t.eq(ship.ship.hull, 5, "hull")
  t.eq(ship.hud.gauges[2].text, "5/9", "hull text")
  t.eq(ship.hud.speed, "Sp: 75/100", "speed")
  t.eq(ship.hud.piloting, true, "pilot light")
  t.gmcp("Ship.Info", { speed = 10, piloting = false })
  ship = t.last("lotj-status-bar", "shipVisible")
  t.eq(ship.hud.speed, "Sp: 10/100", "speed update")
  t.eq(ship.hud.gauges[1].text, "80/100", "partial packet keeps the shield")
  t.gmcp("Ship.Info", {})
  t.eq(t.last("lotj-status-bar", "shipVisible").visible, false, "empty Ship.Info hides the row")
  t.eq(#t.sends(), 0, "Ship.Info is passive")
end }
