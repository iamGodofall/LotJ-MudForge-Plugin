-- Ship HUD rules (src/domain/ship-hud.lua, SHIP-01).
local hud = dofile("src/domain/ship-hud.lua")

-- merge: onGMCPUpdate passes only the packet that arrived, so fields add up;
-- an empty packet (or none) means the player left the ship.
local FULL = { shield = 80, maxShield = 100, hull = 95, maxHull = 100, energy = 60, maxEnergy = 100,
  piloting = true, speed = 75, maxSpeed = 100, posX = 100, posY = 200, posZ = 50 }
local state = hud.merge(nil, FULL)
assert(state.hull == 95 and state.posZ == 50 and state.piloting == true)
assert(state ~= FULL, "a copy, never the packet")
state = hud.merge(state, { speed = 20, piloting = false, extra = "ignored" })
assert(state.speed == 20 and state.piloting == false and state.hull == 95, "partial packet keeps the rest")
assert(state.extra == nil, "only Ship.Info fields are kept")
assert(hud.merge(state, {}) == nil, "empty packet: off the ship")
assert(hud.merge(state, nil) == nil and hud.merge(state, "x") == nil)
assert(hud.merge(nil, { posX = 1 }).posX == 1)

-- view: gauges with value/max and a 0..100 percentage, upstream speed text.
local view = hud.view(hud.merge(nil, FULL))
assert(#view.gauges == 3)
local shield, hull, energy = view.gauges[1], view.gauges[2], view.gauges[3]
assert(shield.id == "shield" and shield.label == "SH" and shield.text == "80/100" and shield.pct == 80)
assert(hull.id == "hull" and hull.label == "HL" and hull.pct == 95)
assert(energy.id == "energy" and energy.label == "EN" and energy.text == "60/100")
assert(view.speed == "Sp: 75/100" and view.piloting == true)

view = hud.view({ hull = 150, maxHull = 100, shield = -5, maxShield = 50, energy = 1, maxEnergy = 3, maxSpeed = 40 })
assert(view.gauges[2].pct == 100 and view.gauges[2].text == "150/100", "over max is clamped, text is not")
assert(view.gauges[1].pct == 0, "negative is clamped")
assert(view.gauges[3].pct == 33, "rounded to a whole percent")
assert(view.speed == "Sp: 0/40", "speed defaults to 0 when maxSpeed is known")
assert(view.piloting == false)

view = hud.view({ posX = 1 })
for _, gauge in ipairs(view.gauges) do
  assert(gauge.text == "N/A" and gauge.pct == nil, "no data: N/A, no bar")
end
assert(view.speed == "Sp: N/A", "no maxSpeed: N/A, as upstream")
assert(hud.view({ hull = 3, maxHull = 0 }).gauges[2].pct == nil, "zero max has no bar")
assert(hud.view({ hull = "3", maxHull = 9 }).gauges[2].text == "N/A", "numbers only")
assert(hud.view(nil) == nil)
print("PASS: ship HUD merges packets and shows gauges, speed and the pilot light")
