-- Vitals and opponent HUD rules (src/domain/vitals-hud.lua, HUD-01).
local hud = dofile("src/domain/vitals-hud.lua")

-- merge: partial Char.Vitals packets add up; a bad packet keeps the state.
local state = hud.merge(nil, { hp = 30, maxHp = 60, move = 120, maxMove = 100, mana = 5, maxMana = 10, wimpy = 15, extra = 1 })
assert(state.hp == 30 and state.wimpy == 15 and state.extra == nil)
local next = hud.merge(state, { hp = 20 })
assert(next.hp == 20 and next.maxHp == 60 and next.mana == 5 and next ~= state, "partial packet keeps the rest")
assert(hud.merge(state, "x") == state and hud.merge(nil, nil) == nil, "bad packet changes nothing")

-- view: clamped gauges, Force only with maxMana > 0, wimpy tick inside the HP range.
local view = hud.view(state)
assert(view.hp.text == "30/60" and view.hp.pct == 50)
assert(view.move.text == "120/100" and view.move.pct == 100, "over max is clamped")
assert(view.force.text == "5/10" and view.force.pct == 50)
assert(view.wimpyPct == 25)

view = hud.view({ hp = -5, maxHp = 60, move = 1, maxMove = 3, mana = 4, maxMana = 0, wimpy = 0 })
assert(view.hp.pct == 0 and view.move.pct == 33)
assert(view.force == nil, "maxMana 0 hides Force")
assert(view.wimpyPct == nil, "no wimpy, no tick")
assert(hud.view({ hp = 5, maxHp = 10, wimpy = 10 }).wimpyPct == nil, "wimpy at max is outside the bar")

view = hud.view({ hp = 5, maxHp = 0, move = "3", maxMove = 9 })
assert(view.hp.text == "" and view.hp.pct == 0, "max 0: empty gauge, as upstream")
assert(view.move.text == "" and view.move.pct == 0, "numbers only")
assert(view.force == nil and view.wimpyPct == nil)
assert(hud.view(nil) == nil)

-- enemy: colour codes stripped, nameless packet hides the opponent.
local enemy = hud.enemy({ name = "&Ra &Wstormtrooper", percent = 42 })
assert(enemy.name == "a stormtrooper" and enemy.pct == 42 and enemy.text == "a stormtrooper - 42%")
enemy = hud.enemy({ name = "&R", percent = 150 })
assert(enemy.name == "Current target" and enemy.pct == 100, "empty name after stripping; clamped")
assert(hud.enemy({ name = "x" }).pct == 0 and hud.enemy({ name = "x" }).text == "x - 0%")
assert(hud.enemy({}) == nil and hud.enemy({ percent = 3 }) == nil and hud.enemy(nil) == nil)
assert(hud.enemy({ name = 5 }) == nil)
print("PASS: vitals HUD merges packets, guards divisions and hides empty opponents")
