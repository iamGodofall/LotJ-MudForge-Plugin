-- Prompt info (top bar): what LotJ's prompt tokens show (HELP PROMPT_TOKENS):
-- speaking tone (%D), time of day (%W), ambience (%J) and the OOC limit
-- (%b as a number, %B as bars). Reads LotJ's own default prompts
-- ("Tone: [ none ]", "{Ambience: average }", "[OOC: ||||||]") and the deck
-- prompt (DECK_PROMPT: "Tone: none  Time: day  Ambience: average  OOC: 6").
-- Pure.

-- The prompt the AUTO panel offers: every token the top bar reads, after
-- the vitals the room card and the deck already read.
local DECK_PROMPT = "prompt Health: %h/%H  Movement: %v/%V  Tone: %D  Time: %W  Ambience: %J  OOC: %b%_"

local function value(line, key)
  local text = line:match(key .. ":%s*%[%s*(.-)%s*%]")
    or line:match(key .. ":%s*([^%[%]{}]-)%s*}")
    or line:match(key .. ":%s*([%w%-']+)")
  if text == nil or text == "" then return nil end
  return text
end

-- parse(line) -> { tone, time, ambience, ooc } with the fields the line has, or nil.
local function parse(line)
  if type(line) ~= "string" then return nil end
  local out, found = {}, false
  for field, key in pairs({ tone = "Tone", time = "Time", ambience = "Ambience" }) do
    local text = value(line, key)
    if text then out[field], found = text:lower(), true end
  end
  local number = line:match("OOC:%s*[%[{]?%s*(%d+)")
  local bars = line:match("OOC:%s*[%[{]?%s*(|+)")
  if number or bars then
    out.ooc, found = tonumber(number) or #bars, true
  end
  return found and out or nil
end

return { parse = parse, DECK_PROMPT = DECK_PROMPT }
