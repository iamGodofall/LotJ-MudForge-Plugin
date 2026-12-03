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

do -- HUD-05: the rest of the deck prompt (HELP PROMPT_TOKENS %w %q/%Q %k %g %G)
  local line = "Health: 1600/1600  Movement: 1000/1000  Tone: none  Time: day  Ambience: average  OOC: 6"
    .. "  Lang: Huttese  Carry: 14/600  Comm: 1234  Timer: 2  Mind: (0) You feel great."
  local p = info.parse(line)
  assert(p.lang == "Huttese" and p.carry == 14 and p.maxCarry == 600 and p.comm == "1234" and p.timer == 2, line)
  assert(p.mind == "You feel great", p.mind)
  local none = info.parse("Health: 1/1  Lang: Galactic Basic  Comm: (none)  Timer: 0  Mind: Dazed")
  assert(none.lang == "Galactic Basic" and none.comm == nil and none.timer == 0 and none.mind == "Dazed")
  assert(info.parse("Lang:   Comm:  ") == nil, "empty values are none")
  -- live 2026-12-03: with no comm set, %k prints "-".
  assert(info.parse("Health: 1/1  Lang: Huttese  Comm: -  Mind: 0").comm == nil, "\"-\" is no comm")
  for _, token in ipairs({ "%%w", "%%q/%%Q", "%%k", "%%g", "%%G" }) do assert(info.DECK_PROMPT:find(token), token) end
  assert(info.DECK_PROMPT:find("Mind: %%G%%_$"), "the free-text value goes last")
  print("PASS: language, carry weight, comlink, action timer and mental state come from the deck prompt")
end
