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

do -- signal(event, state): the game's lines stand in for the Ship.Info LotJ never sends
  -- on boarding, leaving or landing (live 2026-12-02)
  local off, aboard = gates.ship({}), gates.ship({ hull = 60, piloting = true, posX = 1 })
  assert(next(gates.signal("leftShip", aboard)) == nil and gates.signal("leftShip", off) == nil)
  assert(gates.signal("boarded", off).boarded and gates.signal("boarded", nil).boarded and gates.signal("boarded", aboard) == nil)
  assert(gates.signal("landed", aboard).landed and gates.signal("landed", off) == nil and gates.signal("launch", off) == nil)
  local landed = gates.ship(gates.signal("landed", aboard), aboard)
  assert(landed.aboard and landed.piloting and not landed.space, "landed: aboard, at the controls, not in space")
  local boarded = gates.ship(gates.signal("boarded", off), off)
  assert(boarded.aboard and not boarded.piloting and not boarded.space)
  print("PASS: boarding, leaving and landing come from the game's lines")
end
do -- Live 2026-12-08: at the controls on the pad, the canopy showed stars. LotJ sends
  -- posX while the ship sits docked, so after boarding or landing posX alone is not
  -- space: the launch line is. Loaded mid-flight (no line seen), posX still decides.
  local off = gates.ship({})
  local onPad = gates.ship({ piloting = true, posX = 5, posY = 0, posZ = 0 }, gates.ship(gates.signal("boarded", off), off))
  assert(onPad.aboard and onPad.piloting and not onPad.space, "boarded on a pad: posX alone is not space")
  local launched = gates.ship(gates.signal("launch", onPad), onPad)
  assert(launched.space and launched.piloting, "the launch line puts it in space")
  assert(gates.ship({ posX = 6 }, launched).space, "and posX keeps it there")
  local landed = gates.ship(gates.signal("landed", launched), launched)
  assert(not gates.ship({ posX = 7 }, landed).space, "landed: posX alone is not space again")
  assert(gates.ship({ piloting = true, posX = 1 }).space, "no line seen (loaded mid-flight): posX decides")
  assert(gates.ship({ posX = 5, speed = 40 }, onPad).space, "moving: the launch line was missed, it is space")
  assert(gates.ship({ posX = 5, speed = 0 }, onPad).space == false, "still on the pad")
  assert(gates.signal("hyperjump", onPad).launched, "a hyperjump is space too")
  print("PASS: a docked ship is not in space until the launch line")
end
