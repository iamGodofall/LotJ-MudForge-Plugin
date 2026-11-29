-- Combat statistics rules (src/domain/combat-stats.lua, HUD-03), as upstream
-- combatstats print: average damage, accuracy, dodge rate, average damage taken.
local stats = dofile("src/domain/combat-stats.lua")
local combat = dofile("src/domain/combat-line.lua")

local function feed(state, lines)
  for _, line in ipairs(lines) do state = stats.record(state, combat.classify(line)) end
  return state
end

local empty = stats.empty()
local view = stats.view(empty)
assert(view.damageDealt == 0 and view.attacks == 0 and view.hitsGiven == 0 and view.misses == 0)
assert(view.hitsTaken == 0 and view.dodges == 0 and view.damageTaken == 0)
assert(view.avgDamage == "0" and view.accuracy == "0" and view.dodgeRate == "0" and view.avgTaken == "0")

-- Fixture-shaped lines: 3 hits (42 + 0 + 9), 1 miss, 2 dodges, 2 hits taken.
local state = feed(empty, {
  "Your blaster bolt hits a stormtrooper. (42)",
  "Your blaster bolt misses a stormtrooper. (0)",
  "You attempt to counter...Your fist hits a droid. (9)",
  "You miss the bounty hunter.",
  "You dodge a stormtrooper's attack.",
  "A gamorrean guard misses you.",
  "A stormtrooper's blaster bolt hits you.",
  "The rancor's claw DISEMBOWLS you!",
  "You say 'hello'",
})
assert(empty.attacks == 0, "record never changes the old state")
view = stats.view(state)
assert(view.damageDealt == 51 and view.attacks == 4 and view.hitsGiven == 3 and view.misses == 1)
assert(view.hitsTaken == 2 and view.dodges == 2)
assert(view.avgDamage == "17.00", "damage / hits given, upstream %.2f")
assert(view.accuracy == "75.00%", "hits given / attacks")
assert(view.dodgeRate == "50.00%", "dodges / (hits taken + dodges)")

-- Damage taken: HP drops between Char.Vitals packets, as upstream's prompt trigger.
state = stats.vitals(state, 100)
assert(stats.view(state).damageTaken == 0, "the first reading only sets the baseline")
state = stats.vitals(stats.vitals(stats.vitals(state, 90), 95), 80)
view = stats.view(state)
assert(view.damageTaken == 25 and view.avgTaken == "12.50", "drops add up, healing does not count")
assert(stats.vitals(state, "x") == state and stats.vitals(state, nil) == state, "no HP, no change")
state = stats.forget(state)
assert(stats.view(stats.vitals(state, 10)).damageTaken == 25, "after forget the next reading is a new baseline")

-- Guards: a hit without a numeric damage counts the hit only; no division by zero.
state = stats.record(empty, { kind = "hit" })
view = stats.view(state)
assert(view.hitsGiven == 1 and view.damageDealt == 0 and view.avgDamage == "0.00")
view = stats.view(stats.record(empty, { kind = "miss" }))
assert(view.avgDamage == "0" and view.accuracy == "0.00%", "only misses: no average damage")
view = stats.view(stats.vitals(stats.vitals(empty, 10), 5))
assert(view.damageTaken == 5 and view.avgTaken == "0", "damage with no counted hit")
assert(stats.record(empty, nil) == empty and stats.record(empty, { kind = "other" }) == empty)

-- lines(view): the upstream print layout.
local lines = stats.lines(stats.view(feed(empty, { "Your fist hits a droid. (4)", "You miss a droid." })))
assert(lines[1] == "Raw data:")
assert(lines[2] == "Damage       = 4" and lines[3] == "Attacks      = 2" and lines[4] == "Hits given   = 1")
assert(lines[5] == "Misses       = 1" and lines[6] == "Damage taken = 0" and lines[7] == "Hits taken   = 0")
assert(lines[8] == "Dodges       = 0")
assert(lines[9] == "Average damage = 4.00" and lines[10] == "Accuracy = 50.00%")
assert(lines[11] == "Dodge rate = 0" and lines[12] == "Avdam taken = 0" and #lines == 12)
print("PASS: combat stats count, average and guard like upstream combatstats")
