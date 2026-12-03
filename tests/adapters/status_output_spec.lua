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
  facts = status.parser("score").facts({ "Score for Testchar the Hutt", "Physical status: You are standing. " })
  assert(facts.position == "standing", "LotJ's own score line (live)")
  print("PASS: score gives the position")
end

do -- practice: recorded live on LotJ (Newbie Academy, 2026-12-01)
  local block, facts = run("practice", fixture("practice"))
  assert(#block == 10 and block[10]:find("^To see"), "the hint line belongs to the answer; the prompt ends it")
  assert(facts.skills["first aid"] and facts.skills.research and facts.skills["vibro-blades"] and facts.skills.blasters)
  assert(facts.skills.search == nil, "search is not learned")
  local count = 0
  for _ in pairs(facts.skills) do count = count + 1 end
  assert(count == 20, "18 skills and 2 weapons")
  print("PASS: practice lists the learned skills")
end

do
  assert(status.parser("look") == nil)
  assert(#status.COMMANDS == 4 and status.FACTS.equipment[2] == "wields" and status.FACTS.practice[1] == "skills")
  print("PASS: only the read-only status commands have parsers")
end

do -- posture lines (SMAUG wording, LotJ's base) tell the position
  local cases = {
    ["You sit down."] = "sitting", ["You wake and sit up."] = "sitting", ["You are already sitting."] = "sitting",
    ["You rest."] = "resting", ["You sit down and rest."] = "resting", ["You are already resting."] = "resting",
    ["You go to sleep."] = "sleeping", ["You are already sound asleep."] = "sleeping",
    ["You stand up."] = "standing", ["You wake and stand up."] = "standing", ["You are already standing."] = "standing",
  }
  for line, position in pairs(cases) do assert(status.position(line) == position, line) end
  assert(status.position("Ana sits down.") == nil and status.position(nil) == nil)
  print("PASS: posture lines give the position")
end

do -- DECK-8: LotJ's own posture lines, recorded live 2026-12-03 (fixture posture-lotj.tsv)
  local count = 0
  for line in io.lines("tests/fixtures/status-output/posture-lotj.tsv") do
    line = line:gsub("\r$", "")
    local text, position = line:match("^([^#][^\t]*)\t(%S+)$")
    if text then
      count = count + 1
      local want = position ~= "-" and position or nil
      assert(status.position(text) == want, text .. " -> " .. tostring(status.position(text)))
    end
  end
  assert(count == 10, "every recorded line is checked")
  print("PASS: LotJ posture lines give the position (wake leaves you standing)")
end
