-- Prompt info (src/domain/prompt-info.lua) on LotJ's default prompts (HELP
-- PROMPT FPROMPT) and the deck prompt.
local info = dofile("src/domain/prompt-info.lua")

do
  local two = info.parse("HP: 500/500 [OOC: ||||||] Time: [ day ] Tone: [ none ] Movement: 100% >")
  assert(two.ooc == 6 and two.time == "day" and two.tone == "none" and two.ambience == nil)
  local three = info.parse("{Tone: none } {Time: day } {Ambience: average }")
  assert(three.tone == "none" and three.time == "day" and three.ambience == "average" and three.ooc == nil)
  assert(info.parse("{Health: 500/500} {OOC:||||||} [*] {Movement: 1000/1000} []").ooc == 6)
  local deck = info.parse("Health: 1600/1600  Movement: 1000/1000  Tone: Gruff  Time: night  Ambience: LOUD  OOC: 4")
  assert(deck.tone == "gruff" and deck.time == "night" and deck.ambience == "loud" and deck.ooc == 4)
  assert(info.parse("Health: 100%  Movement: 100%") == nil and info.parse(nil) == nil)
  assert(info.parse("Tone: [ ]") == nil, "an empty value is no value")
  assert(info.DECK_PROMPT:find("%%D") and info.DECK_PROMPT:find("%%b"))
  print("PASS: tone, time of day, ambience and the OOC limit come from the prompt")
end
