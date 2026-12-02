-- Ship position (src/domain/ship-position.lua): coordinates and the flight
-- update line LotJ prints in space.
local pos = dofile("src/domain/ship-position.lua")

do
  local p = pos.observe(1, -2, 3.5)
  assert(p.x == 1 and p.y == -2 and p.z == 3.5)
  assert(pos.observe(1, 2) == nil and pos.observe(0 / 0, 1, 1) == nil and pos.observe(math.huge, 1, 1) == nil)
  print("PASS: observe keeps finite coordinates")
end

do -- recorded live 2026-12-02 (Z-95 loaner near Kafrene)
  local r = pos.readout("Speed: 75  Fuel Level: 97%  Coords: 4337 6405 3400")
  assert(r.speed == 75 and r.fuel == 97 and r.x == 4337 and r.y == 6405 and r.z == 3400)
  assert(pos.readout("Speed: 0  Fuel Level: 100%  Coords: -12 0 -5").x == -12)
  assert(pos.readout("Speed: fast") == nil and pos.readout(nil) == nil)
  print("PASS: the flight update line gives speed, fuel and coordinates")
end
