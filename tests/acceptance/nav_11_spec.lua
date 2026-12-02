-- NAV-11 · Autoflight to a planet, through the whole plugin (fake host).
-- The anti-bot rule is documented (HELP BOTTING, docs/ROADMAP.md): flying is
-- not a bot skill, so lotj-fly runs only while the player is present.
local fake_host = dofile("tests/support/fake_host.lua")
local host = fake_host.new()
host.loadPlugin()

host.commands["lotj-fly"]("ship Red Five")
host.commands["lotj-fly"]("enter none")
host.commands["lotj-fly"]("exit none")
assert(host.tables["lotj-fly"].ship == "Red Five", "the setup is kept per world")
host.commands["lotj-fly"]("Corellia")
assert(host.executed[1] == 'open "Red Five"')
host.line("It's already open!")
assert(host.executed[#host.executed] == "autorecharge on" and host.executed[#host.executed - 1] == "launch")
host.line("The ship leaves the platform far behind as it flies into space.")
assert(host.executed[#host.executed] == 'showplanet "Corellia"')
for _, line in ipairs({ "You use the datapad to lookup the information.", "Starsystem: Corellia system",
  "Coordinates: 10 -20 30", "Use 'SHOWPLANET <planet> NEWS' for current events." }) do
  assert(host.line(line) == false, "the lookup stays off the RP LOG: " .. line)
end
assert(host.executed[#host.executed] == 'calculate "Corellia" 10 -20 530')
host.line("[Status]: Hyperspace calculations have been completed.")
assert(host.executed[#host.executed] == "hyper")
host.line("The ship lurches slightly as it comes out of hyperspace.")
assert(host.executed[#host.executed] == 'course "Corellia"')
host.line("You begin orbiting Corellia.")
assert(host.executed[#host.executed] == 'land "Corellia"')
host.line("Possible choices for Corellia:")
host.line("Coronet City (Max: Freighter)")
host.fireTimers(1000)
assert(host.executed[#host.executed] == 'land "Corellia" Coronet City')
host.line("Landing sequence complete.")
assert(host.executed[#host.executed] == "refuel 'Red Five' full")

host.gmcp("Char.Info", { name = "Testchar", botting = true })
local count = #host.executed
host.commands["lotj-fly"]("Corellia")
assert(#host.executed == count, "never under the BOTTING flag")
print("PASS: NAV-11 autoflight flies pad to pad, only while the player is present")
