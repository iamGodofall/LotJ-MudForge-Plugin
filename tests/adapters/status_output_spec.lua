-- Status command output parsers (src/adapters/text/status-output.lua).
-- The fixtures in tests/fixtures/status-output/ are SYNTHETIC: SMAUG-style
-- output written by hand, not recorded from LotJ. Replace them with recorded
-- output when someone captures it in game.
local status = dofile("src/adapters/text/status-output.lua")

local function fixture(name)
  local out = {}
  for line in io.lines("tests/fixtures/status-output/" .. name .. ".txt") do out[#out + 1] = (line:gsub("\r$", "")) end
  return out
end

-- run(command, lines): the lines of the answer block and its facts.
local function run(command, lines)
  local parser = status.parser(command)
  local block, open = {}, false
  for _, line in ipairs(lines) do
    if open and not parser.part(line) then break end
    if open then block[#block + 1] = line end
    if not open and parser.starts(line) then open, block[1] = true, line end
  end
  return block, parser.facts(block)
end

do
  local block, facts = run("inventory", fixture("inventory"))
  assert(#block == 4 and block[1] == "You are carrying:", "the block stops at the blank line")
  assert(#facts.carried == 3 and facts.carried[1] == "a ration pack" and facts.carried[2] == "A Wrist-mounted Comlink")
  block, facts = run("inventory", fixture("inventory-empty"))
  assert(#block == 2 and #facts.carried == 0, "Nothing. carries nothing")
  print("PASS: inventory lists the carried items")
end

do
  local block, facts = run("equipment", fixture("equipment"))
  assert(#block == 5 and facts.wields == true, "the block stops at the first line that is not a slot")
  assert(#facts.worn == 4 and facts.worn[3] == "a DL-44 blaster pistol")
  block, facts = run("equipment", fixture("equipment-empty"))
  assert(#block == 2 and facts.wields == false and #facts.worn == 0)
  facts = status.parser("equipment").facts({ "You are using:", "<dual wielded>  a vibroblade" })
  assert(facts.wields == true)
  print("PASS: equipment lists the worn items and whether one is wielded")
end

do
  local block, facts = run("score", fixture("score"))
  assert(#block == 5 and facts.position == "resting")
  facts = status.parser("score").facts({ "Score for Kel.", "Position: Sleeping" })
  assert(facts.position == "sleeping")
  facts = status.parser("score").facts({ "Score for Kel.", "You are fighting." })
  assert(facts.position == nil, "a position outside the vocabulary stays unknown")
  print("PASS: score gives the position")
end

do
  assert(status.parser("look") == nil)
  assert(#status.COMMANDS == 3 and status.FACTS.equipment[2] == "wields")
  print("PASS: only the read-only status commands have parsers")
end
