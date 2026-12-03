-- Room hints (ROOM-07, src/domain/room-hints.lua): the commands a room's
-- text tells the player to type, as keys. Real LotJ text in tests/fixtures/room-hints.
local hints = dofile("src/domain/room-hints.lua")
local words = dofile("src/domain/command-words.lua")

local function labels(list)
  local out = {}
  for i, hint in ipairs(list) do out[i] = hint.label end
  return table.concat(out, "|")
end

do -- every case of the fixture
  local cases, text = 0, {}
  for line in io.lines("tests/fixtures/room-hints/help-and-guides.txt") do
    local expected = line:match("^=>%s*(.-)%s*$")
    if expected then
      local got = labels(hints.find(text, words))
      assert(got == expected, table.concat(text, " ") .. "\n  got: " .. got .. "\n  expected: " .. expected)
      cases, text = cases + 1, {}
    elseif line ~= "" then
      text[#text + 1] = line
    end
  end
  assert(cases == 6, cases)
  print("PASS: the commands LotJ's own text suggests become keys (" .. cases .. " cases)")
end

do -- what a key does, and the limits
  local got = hints.find({ "Type 'HAIL (LOCATION)' or use hail hotel." }, words)
  assert(got[1].prefill == "hail " and got[1].command == nil)
  assert(got[2].command == "hail hotel" and got[2].prefill == nil)
  assert(#hints.find({ "type HAIL", "now type HAIL again, then 'hail'" }, words) == 1, "one key per command")
  local many = hints.find({ "Type SCORE, MONEY, HAIL, NEWS, NOTE, MAIL, TIME and SAVE." }, words)
  assert(#many == hints.MAX, #many)
  assert(#hints.find({ "Don't type 'hail' here: it's not for you." }, words) == 1, "apostrophes are not quotes")
  assert(#hints.find({ "Type the word 'fly'." }, { fly = true }) == 1)
  assert(#hints.find({ "type xyzzy now" }, words) == 0 and #hints.find(nil, words) == 0 and #hints.find({ 7 }, nil) == 0)
  assert(#hints.find({ "Type 'hail" }, words) == 0, "an unclosed quote is no phrase")
  print("PASS: a hint sends its command, or prefills one that needs a place")
end
