-- Flight event lines (src/domain/flight-events.lua, NAV-04..07), copied from upstream triggers.
local events = dofile("src/domain/flight-events.lua")

local cases = {
  { "The ship leaves the platform far behind as it flies into space.", "launch" },
  { "The ship leaves the platform far behind as it completes its inaugural launch.", "launch" },
  { "Hyperjump complete.", "hyperjump" },
  { "[Status]: Hyperspace calculations have been completed.", "hyperReady" },
  { "A burst of chaff is released from the ship.", "chaff" },
  { "The chaff has cleared, leaving the ship vulnerable again.", "chaffClear" },
  { "You exit the ship.", "leftShip" },
  { "Jaina says 'Hyperjump complete.'", nil },
  { "[Status]: Hyperspace calculations have been completed. ", nil },
  { "", nil },
}
for _, case in ipairs(cases) do
  assert(events.classify(case[1]) == case[2], case[1])
end
assert(events.classify(nil) == nil and events.classify(42) == nil)
print("PASS: launch, hyperjump, hyperspace ready, chaff and exit lines")
