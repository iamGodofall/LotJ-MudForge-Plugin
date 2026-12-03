-- DECK-29: the outcome of a sent command, from the game's answer (the lines
-- between its echo and the next prompt). Pure: no host calls.
--   classify(lines) -> "ok" | "incomplete" | "fail"
--     fail        the game refused it ("Huh?", "They aren't here.", "You do not have that item.")
--     incomplete  it needs more ("Get what?", "Tell whom what?", "Syntax: ...", "Usage: ...")
--     ok          anything else, no answer included
--   The first line that matches a rule decides; game lines around it (a
--   room's ambience, a chat line) do not.
--   answer(lines) -> the hover text: the lines without colour codes or
--     blanks, at most MAX_LINES (then "…").
--   commands(text) -> how many prompts a sent text answers with (";" stacking).
-- Rules from tests/fixtures/command-outcomes.tsv (live LotJ answers, the
-- upstream LotJ Mudlet triggers and the SWR/SMAUG base text).
local MAX_LINES = 12

-- Lower-case patterns, matched against the trimmed, colourless line.
local FAIL = {
  "^huh%?$",
  "aren't here%.?$", "isn't here%.?$", "^no one by that name",
  "^you can't ", "^you cannot ", "^you can not ",
  "^you do not have ", "^you don't have ",
  "^you do not see ", "^you don't see ", "^i see no ", "^you see no ",
  "^you don't seem to ", "^you must ", "^you need ",
  "^you are not ", "^you aren't ", "^you failed",
  "^there is no ", "^nothing like that",
  "^alas, ", "^the door is closed", "^nah%.%.%.", "^in your dreams",
  "^you are too exhausted", "^that room is private",
}
local INCOMPLETE = {
  "^syntax:", "^usage:", "^syntax ",
}

local function clean(line)
  if type(line) ~= "string" then return "" end
  return (line:gsub("\27%[[%d;]*%a", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- "Get what?", "Give what to whom?", "Wear, wield, or hold what?", "Land where?":
-- a short question ending in what/whom/where.
local function asksMore(lower)
  if not (lower:match(" what%?$") or lower:match(" whom%?$") or lower:match(" where%?$")) then return false end
  local _, words = lower:gsub("%S+", "")
  return words <= 6 and not lower:find("['\"]")
end

local function lineOutcome(line)
  local lower = clean(line):lower()
  if lower == "" then return nil end
  for _, pattern in ipairs(FAIL) do
    if lower:find(pattern) then return "fail" end
  end
  for _, pattern in ipairs(INCOMPLETE) do
    if lower:find(pattern) then return "incomplete" end
  end
  if asksMore(lower) then return "incomplete" end
  return nil
end

local function classify(lines)
  for _, line in ipairs(lines or {}) do
    local found = lineOutcome(line)
    if found then return found end
  end
  return "ok"
end

local function answer(lines)
  local out = {}
  for _, line in ipairs(lines or {}) do
    local text = clean(line)
    if text ~= "" then
      if #out == MAX_LINES then out[#out + 1] = "…"; break end
      out[#out + 1] = text
    end
  end
  return table.concat(out, "\n")
end

local function commands(text)
  local count = 0
  for part in (tostring(text or "") .. ";"):gmatch("([^;]*);") do
    if part:match("%S") then count = count + 1 end
  end
  return math.max(count, 1)
end

return { classify = classify, answer = answer, commands = commands, MAX_LINES = MAX_LINES }
