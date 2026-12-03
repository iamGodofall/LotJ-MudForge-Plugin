-- Prompt info (top bar): what LotJ's prompt tokens show (HELP PROMPT_TOKENS):
-- speaking tone (%D), time of day (%W), ambience (%J) and the OOC limit
-- (%b as a number, %B as bars). Reads LotJ's own default prompts
-- ("Tone: [ none ]", "{Ambience: average }", "[OOC: ||||||]") and the deck
-- prompt (DECK_PROMPT: "Tone: none  Time: day  Ambience: average  OOC: 6").
-- HUD-05: the deck prompt also carries the language (%w), carry weight
-- (%q/%Q), comlink channel (%k), action timer (%g) and mental state (%G),
-- which no GMCP package sends (docs/lotj-feedback.md 2.7). Pure.

-- The prompt the AUTO panel offers: every token the top bar reads, after
-- the vitals the room card and the deck already read.
local DECK_PROMPT = "prompt Health: %h/%H  Movement: %v/%V  Tone: %D  Time: %W  Ambience: %J  OOC: %b"
  .. "  Lang: %w  Carry: %q/%Q  Comm: %k  Timer: %g  Mind: %G%_"

local function value(line, key)
  local text = line:match(key .. ":%s*%[%s*(.-)%s*%]")
    or line:match(key .. ":%s*([^%[%]{}]-)%s*}")
    or line:match(key .. ":%s*([%w%-']+)")
  if text == nil or text == "" then return nil end
  return text
end

-- field(line, key): a deck-prompt value, up to two spaces or the end.
local function field(line, key)
  local text = line:match(key .. ":%s*(.-)%s%s") or line:match(key .. ":%s*(.-)%s*$")
  -- An empty value lets the match run into the next "Key:".
  if text == nil or text == "" or text:match("^%a+:") then return nil end
  return text
end

-- parse(line) -> { tone, time, ambience, ooc, lang, carry, maxCarry, comm,
-- timer, mind } with the fields the line has, or nil.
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
  local lang = field(line, "Lang")
  if lang then out.lang, found = lang, true end
  local carry, maxCarry = line:match("Carry:%s*(%d+)/(%d+)")
  if carry then out.carry, out.maxCarry, found = tonumber(carry), tonumber(maxCarry), true end
  local comm = field(line, "Comm")
  if comm and comm ~= "-" and not comm:lower():match("^%(?none%)?$") then out.comm, found = comm, true end
  local timer = line:match("Timer:%s*(%d+)")
  if timer then out.timer, found = tonumber(timer), true end
  -- "(0) You feel great." as in SCORE's Mental status: the words only.
  local mind = field(line, "Mind")
  if mind then
    mind = mind:gsub("^%(%-?%d+%)%s*", ""):gsub("%.$", "")
    if mind ~= "" then out.mind, found = mind, true end
  end
  return found and out or nil
end

return { parse = parse, DECK_PROMPT = DECK_PROMPT }
