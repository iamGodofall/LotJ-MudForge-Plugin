-- UTIL-04 · Autorepair, through the whole plugin (fake host). repairarmor is
-- not a bot skill: it runs only while the player is present (not AFK, no
-- BOTTING flag from Char.Info).
local fake_host = dofile("tests/support/fake_host.lua")
local host = fake_host.new()
host.loadPlugin()

host.commands["lotj-repair"]("add padded vest")
host.commands["lotj-repair"]("add helmet")
host.commands["lotj-repair"]("start")
assert(host.executed[1] == "remove 'padded vest'" and host.executed[2] == "repairarmor 'padded vest'")
host.line("You finish your work and hold up the fully repaired armor.")
assert(host.executed[3] == "remove helmet" and host.executed[4] == "wear 'padded vest'" and host.executed[5] == "repairarmor helmet")
host.line("You finish your work and hold up the fully repaired armor.")
assert(host.executed[6] == "wear helmet" and #host.executed == 6)
assert(host.tables["lotj-repair"] and host.tables["lotj-repair"][2] == "helmet", "the list is kept per world")

host.gmcp("Char.Info", { name = "Testchar", botting = true })
host.commands["lotj-repair"]("start")
assert(#host.executed == 6, "not under the BOTTING flag")
host.gmcp("Char.Info", { name = "Testchar", botting = false })
host.line("You are now afk.")
host.commands["lotj-repair"]("start")
assert(#host.executed == 6, "not while AFK")
host.line("You are no longer afk.")
host.commands["lotj-repair"]("start")
assert(host.executed[7] == "remove 'padded vest'")
print("PASS: UTIL-04 autorepair repairs the list in turn, only while the player is present")
