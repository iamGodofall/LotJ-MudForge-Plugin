-- Flight gates (src/domain/flight-gates.lua, NAV-10).
local gates = dofile("src/domain/flight-gates.lua")
local R = gates.REASONS

local keys = { { label = "LAUNCH" }, { label = "LAND" }, { label = "AUTOPILOT" }, { label = "EJECT" } }
local function reasons(station, state, list)
  local out = {}
  for _, gate in ipairs(gates.gates(station, list or keys, state)) do out[gate.index] = gate.reason end
  return out
end

assert(next(reasons("pilot", nil)) == nil, "unknown state blocks nothing")
local away = reasons("pilot", gates.ship({}))
assert(away[1] == R.aboard and away[2] == R.aboard and away[3] == R.aboard and away[4] == nil)
local passenger = reasons("pilot", gates.ship({ hull = 1 }))
assert(passenger[1] == R.piloting and passenger[3] == R.piloting)
local landed = reasons("pilot", gates.ship({ piloting = true, hull = 1 }))
assert(landed[1] == nil and landed[2] == R.space and landed[3] == nil)
local flying = reasons("pilot", gates.ship({ piloting = true, posX = 0, posY = 0, posZ = 0 }))
assert(flying[1] == nil and flying[2] == nil, "LAUNCH is never blocked by a stale position")
local spaceState = gates.ship({ piloting = true, posX = 0 })
local partial = gates.ship({ speed = 10 }, spaceState)
assert(partial.piloting and partial.space, "a packet without piloting or posX keeps the last values")
assert(gates.ship({ piloting = false }, spaceState).piloting == false, "an explicit value wins")
assert(gates.ship({ speed = 1 }, { aboard = false }).piloting == false, "after leaving the ship nothing carries over")
local nav = { { label = "RADAR" }, { label = "CALCULATE" }, { label = "INFO" } }
local seated = reasons("nav", gates.ship({ hull = 1 }), nav)
assert(seated[1] == nil and seated[2] == R.piloting and seated[3] == nil, "radar needs only a ship")
assert(reasons("nav", gates.ship(nil), nav)[1] == R.aboard)
assert(next(reasons("combat", gates.ship({}))) == nil and #gates.gates("pilot", nil, nil) == 0)
assert(gates.uses("pilot") and gates.uses("nav") and not gates.uses("trade"))
assert(gates.ship({ piloting = "yes" }).piloting == false, "only a real true means the pilot seat")
print("PASS: flight keys follow aboard, pilot seat and space from Ship.Info")

do -- the gates list has no holes (a nil append reaches a widget as null in MudForge)
  local gates = dofile("src/domain/flight-gates.lua")
  local keys = { { label = "LAUNCH" }, { label = "OTHER" }, { label = "LAND" } }
  local out = gates.gates("pilot", keys, { aboard = true, piloting = false, space = false })
  local count = 0
  for _ in pairs(out) do count = count + 1 end
  assert(count == #out, "a contiguous list")
  print("PASS: flight gates list has no holes")
end

do -- offShip(room, state): LotJ sends no Ship.Info on leaving (live 2026-12-02);
  -- a ship's rooms have no planet, so a room with one means you are off the ship.
  local aboard = gates.ship({ hull = 60, piloting = true })
  assert(gates.offShip({ vnum = 614, name = "Rental Garage", planet = "Ring of Kafrene" }, aboard) == true)
  assert(gates.offShip({ vnum = 73713, name = "Z-95 Academy Trainer Cockpit" }, aboard) == false, "a ship room")
  assert(gates.offShip({ vnum = 1, planet = "" }, aboard) == false and gates.offShip("junk", aboard) == false)
  assert(gates.offShip({ planet = "Kuat" }, gates.ship({})) == false, "already off: nothing to clear")
  assert(gates.offShip({ planet = "Kuat" }, nil) == false)
  print("PASS: a room with a planet means you left the ship")
end

do -- onShip(room, state): boarding sends no Ship.Info either; a named room
  -- without a planet is a ship's room
  local off = gates.ship({})
  assert(gates.onShip({ vnum = 73713, name = "Z-95 Academy Trainer Cockpit" }, off) == true)
  assert(gates.onShip({ vnum = 73713, name = "Cockpit", planet = "" }, nil) == true, "no state yet")
  assert(gates.onShip({ vnum = 614, name = "Rental Garage", planet = "Ring of Kafrene" }, off) == false)
  assert(gates.onShip({ vnum = 73713, name = "Cockpit" }, gates.ship({ hull = 1 })) == false, "already aboard")
  assert(gates.onShip({ vnum = 1 }, off) == false and gates.onShip("junk", off) == false, "a packet without a name says nothing")
  local boarded = gates.ship({ boarded = true }, off)
  assert(boarded.aboard and not boarded.piloting and not boarded.space)
  print("PASS: a named room without a planet means you are aboard")
end
