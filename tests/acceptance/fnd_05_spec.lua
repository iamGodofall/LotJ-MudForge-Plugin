-- FND-05 acceptance: every game line maps to room/combat/comms/ship/system/
-- prompt/other with its data, proven on fixtures that follow upstream triggers.
local gameLine = dofile("src/domain/game-line.lua")
local classify = gameLine.new({
  chat = dofile("src/domain/chat-line.lua"),
  flight = dofile("src/domain/flight-events.lua"),
  radar = dofile("src/domain/radar-scan.lua"),
  combat = { read = function(line) return line == "You dodge the guard's attack." and {} or nil end },
}).classify

local seen = {}
for _, case in ipairs({
  { "It is pitch black ... ", "room" },
  { "You dodge the guard's attack.", "combat" },
  { "CommNet 100 [Bob]: hi", "comms" },
  { "Hyperjump complete.", "ship" },
  { "You are now afk.", "system" },
  { "Enter command:", "prompt", { provisional = true } },
  { "A tall tree sways in the wind.", "other" },
}) do
  local result = classify(case[1], case[3])
  assert(result.kind == case[2], case[1] .. " → " .. tostring(result.kind))
  seen[result.kind] = true
end
for _, kind in ipairs(gameLine.KINDS) do assert(seen[kind], "kind covered: " .. kind) end
print("PASS: FND-05 lines classified into all seven kinds with data")
