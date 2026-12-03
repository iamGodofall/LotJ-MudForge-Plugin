-- DECK-29: the outcome of a sent command from the game's answer
-- (src/domain/command-outcome.lua). Every row of
-- tests/fixtures/command-outcomes.tsv must land in its outcome.
local outcome = dofile("src/domain/command-outcome.lua")

local function split(answer)
  if answer == "-" then return {} end
  local lines = {}
  for line in (answer .. " | "):gmatch("(.-) | ") do lines[#lines + 1] = line end
  return lines
end

local count, seen = 0, {}
for row in io.lines("tests/fixtures/command-outcomes.tsv") do
  if row:sub(1, 1) ~= "#" and row ~= "" then
    local want, source, command, answer = row:match("^([^\t]+)\t([^\t]+)\t([^\t]+)\t(.*)$")
    assert(want and (source == "live" or source == "mudlet" or source == "swr"), "bad fixture row: " .. row)
    local got = outcome.classify(split(answer))
    assert(got == want, ("%s → %q: %s, expected %s"):format(command, answer, tostring(got), want))
    seen[want] = true
    count = count + 1
  end
end
assert(count >= 40 and seen.ok and seen.incomplete and seen.fail, "fixtures were read")
print(("PASS: %d fixture answers classified ok / incomplete / fail"):format(count))

assert(outcome.classify({}) == "ok" and outcome.classify(nil) == "ok", "no answer: it worked")
assert(outcome.classify({ "", "   " }) == "ok", "blank lines are no answer")
assert(outcome.classify({ "  Huh?  " }) == "fail", "spaces around the answer")
assert(outcome.classify({ "\27[31mHuh?\27[0m" }) == "fail", "colour codes are ignored")
assert(outcome.classify({ "Get what?", "Huh?" }) == "incomplete", "the first telling line decides")
assert(outcome.classify({ "A breeze blows.", "They aren't here." }) == "fail", "a plain line before it does not")
print("PASS: blank, coloured and mixed answers")

assert(outcome.answer({ "", "They aren't here.", "  ", "\27[1mBye\27[0m" }) == "They aren't here.\nBye",
  "answer(): the lines without blanks or colour codes")
assert(outcome.answer({}) == "" and outcome.answer(nil) == "")
local long = {}
for i = 1, outcome.MAX_LINES + 5 do long[i] = "line " .. i end
local text = outcome.answer(long)
assert(select(2, text:gsub("\n", "")) == outcome.MAX_LINES, "at most MAX_LINES lines and a …")
assert(text:sub(-3) == "…", "a cut answer ends with …")
print("PASS: answer() is the hover text")

assert(outcome.commands("n;n;;  e ") == 3 and outcome.commands("look") == 1 and outcome.commands("") == 1,
  "commands(): one prompt per ';'-stacked command")
print("PASS: stacked commands count")
