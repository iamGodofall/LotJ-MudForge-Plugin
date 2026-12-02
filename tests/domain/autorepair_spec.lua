-- Autorepair rules (src/domain/autorepair.lua, UTIL-04): the lines that end a
-- repair, from LotJCommunity Autorepair 2.0 (trigger AutoRepair.next).
local rules = dofile("src/domain/autorepair.lua")

do
  for _, line in ipairs({
    "You need a toolkit to repair the shield with.",
    "You finish your work and hold up the fully repaired armor.",
    "You don't have that item!",
    "It doesn't look very damaged at all!",
    "You finish your work and hold up the fully repaired container.",
    "  You finish your work and hold up the fully repaired shield.  ",
  }) do assert(rules.done(line), line) end
  assert(not rules.done("You finish your work.") and not rules.done(nil))
  print("PASS: the repair answers that move to the next item")
end

do -- the commands of one step (HELP REPAIRARMOR, HELP WEAR HOLD WIELD, HELP REMOVE)
  assert(rules.quote("padded vest") == "'padded vest'" and rules.quote("vest") == "vest")
  local first = rules.step(nil, "padded vest")
  assert(#first == 2 and first[1] == "remove 'padded vest'" and first[2] == "repairarmor 'padded vest'")
  local next = rules.step("padded vest", "helmet")
  assert(next[1] == "remove helmet" and next[2] == "wear 'padded vest'" and next[3] == "repairarmor helmet")
  local last = rules.step("helmet", nil)
  assert(#last == 1 and last[1] == "wear helmet")
  print("PASS: each step removes, re-wears the last item and repairs")
end
