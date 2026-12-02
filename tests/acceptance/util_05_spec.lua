-- UTIL-05 · Autocargo, through the whole plugin (fake host): buy at the
-- first planet, fly with lotj-fly, sell at the next. Not a bot skill: only
-- while the player is present.
local fake_host = dofile("tests/support/fake_host.lua")
local host = fake_host.new()
host.loadPlugin()

for _, args in ipairs({ "ship Red Five", "enter none", "exit none" }) do host.commands["lotj-fly"](args) end
for _, args in ipairs({ "planet Corellia", "cargo Food", "planet Kuat", "cargo Ore", "capacity 100" }) do
  host.commands["lotj-cargo"](args)
end
assert(host.tables["lotj-cargo"].planets[2] == "Kuat", "the route is kept per world")
host.commands["lotj-cargo"]("start")
assert(host.executed[1] == "buycargo 'Red Five' 'Food' 100")
host.line("You purchased 100 units of Food for 2,000 credits.")
assert(host.executed[2] == 'open "Red Five"', "lotj-fly takes it to Kuat")
host.line("It's already open!")
host.line("The ship leaves the platform far behind as it flies into space.")
for _, line in ipairs({ "You use the datapad to lookup the information.", "Starsystem: Kuat system",
  "Coordinates: 1 2 3", "Use 'SHOWPLANET <planet> NEWS' for current events." }) do host.line(line) end
assert(host.executed[#host.executed] == 'calculate "Kuat" 1 2 503')
host.line("Landing sequence complete.")
assert(host.executed[#host.executed] == "sellcargo 'Red Five' 'Food' 100", "landed: sell")
host.line("You sell 100 units of Food for 3,500 credits.")
assert(host.executed[#host.executed] == "buycargo 'Red Five' 'Ore' 100", "then buy Kuat's cargo")
host.line("You are now afk.")
local count = #host.executed
host.line("You purchased 100 units of Ore for 1,000 credits.")
assert(#host.executed == count, "AFK: stopped, no flight")
print("PASS: UTIL-05 autocargo trades along the route with lotj-fly, only while present")
