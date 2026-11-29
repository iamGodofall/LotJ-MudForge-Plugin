-- Combat statistics use case (src/application/combat-stats.lua, HUD-03).
local CombatStats = dofile("src/application/combat-stats.lua")
local rules = dofile("src/domain/combat-stats.lua")
local combat = dofile("src/domain/combat-line.lua")

local published = {}
local app = CombatStats.new({ rules = rules, classify = combat.classify,
  publish = function(view) published[#published + 1] = view end })

app.readLine("You say 'hello'")
app.readLine(nil)
assert(#published == 0, "non-combat lines publish nothing")
app.readLine("Your blaster bolt hits a stormtrooper. (42)")
assert(#published == 1 and published[1].damageDealt == 42 and published[1].avgDamage == "42.00")

app.observeVitals({ hp = 100 })
app.observeVitals({ move = 3 })
app.observeVitals("x")
assert(#published == 1, "a baseline or a packet without hp publishes nothing")
app.observeVitals({ hp = 70 })
assert(#published == 2 and published[2].damageTaken == 30)
app.observeVitals({ hp = 80 })
assert(#published == 2, "healing changes nothing visible")

app.disconnected()
app.observeVitals({ hp = 10 })
assert(#published == 2, "after a disconnect the next HP is a new baseline")

local lines = app.command("")
assert(lines[1] == "Raw data:" and lines[2] == "Damage       = 42")
assert(app.command(" print ")[2] == "Damage       = 42")
assert(app.command("help")[1]:find("combatstats", 1, true))
assert(app.command("clear")[1] == "Combatstats cleared")
assert(#published == 3 and published[3].damageDealt == 0 and published[3].damageTaken == 0)
app.observeVitals({ hp = 5 })
assert(#published == 3, "clear also resets the HP baseline")
assert(app.command("nope")[1]:find("combatstats help", 1, true))
assert(app.view().damageDealt == 0)
print("PASS: combat stats use case reads lines and vitals, prints, clears")
