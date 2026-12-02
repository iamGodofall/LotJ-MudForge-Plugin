-- NAV-04 acceptance: launch, hyperjump and inaugural launch lines send one
-- `radar` each; lotj-set auto_radar off stops it.
local fake_host = dofile("tests/support/fake_host.lua")

local LINES = {
  "The ship leaves the platform far behind as it flies into space.",
  "Hyperjump complete.",
  "The ship leaves the platform far behind as it completes its inaugural launch.",
}
local host = fake_host.new()
host.loadPlugin()
for index, line in ipairs(LINES) do
  host.line(line)
  for _, timer in ipairs(host.timers) do
    if not timer.cancelled and timer.interval ~= 20000 then timer.callback() end
  end
  assert(#host.sends == index and host.sends[index] == "radar", "1 `radar` per line: " .. line)
end
host.commands["lotj-set"]("auto_radar off")
host.line(LINES[2])
assert(#host.sends == #LINES, "can be turned off in settings")
print("PASS: NAV-04 one radar per launch or hyperjump, switchable")
