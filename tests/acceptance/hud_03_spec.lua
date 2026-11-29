-- HUD-03 acceptance: combat statistics from combat lines and vitals, in the
-- comms hub Stats tab and the combatstats command (upstream combatstats.mpackage).
-- Still to check in MudForge: real LotJ combat lines and the Stats tab layout.
local fake_host = dofile("tests/support/fake_host.lua")
local HUB = "lotj-comms-hub"

local host = fake_host.new()
host.loadPlugin()
host.gmcp("Char.Vitals", { hp = 100, maxHp = 100 })
host.line("Your blaster bolt hits a stormtrooper. (42)")
host.line("You miss the bounty hunter.")
host.line("You dodge a stormtrooper's attack.")
host.line("A stormtrooper's blaster bolt hits you.")
host.gmcp("Char.Vitals", { hp = 88 })
local stats = host.last(HUB, "combatStats").stats
assert(stats.damageDealt == 42 and stats.attacks == 2 and stats.hitsGiven == 1 and stats.misses == 1)
assert(stats.dodges == 1 and stats.hitsTaken == 1 and stats.damageTaken == 12)
assert(stats.avgDamage == "42.00" and stats.accuracy == "50.00%" and stats.dodgeRate == "50.00%" and stats.avgTaken == "12.00")
assert(host.last("lotj-status-bar", "vitals").view.hp.text == "88/100", "the vitals HUD still gets the packet")

local command = assert(host.commands.combatstats, "combatstats command registered")
local before = host.count("print")
command("print")
assert(host.count("print") - before == 12, "print shows the upstream layout")
command("clear")
assert(host.last(HUB, "combatStats").stats.damageDealt == 0)

host.line("Your fist hits a droid. (5)", "other-session")
assert(host.last(HUB, "combatStats").stats.hitsGiven == 0, "lines from another session are ignored")
assert(#host.sends == 0, "statistics are passive")
print("PASS: HUD-03 combat statistics reach the Stats tab and the command")
