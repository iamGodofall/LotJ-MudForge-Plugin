-- Skills bar (DECK-27, src/domain/skill-bar.lua): the live-use skills a
-- character has (practice), grouped by class (slist), from data only.
local data = dofile("src/domain/skill-bar-data.lua")
local skillBar = dofile("src/domain/skill-bar.lua").new(data)

-- The class map comes from the live `slist all`: every class, no crafting or learning.
local classes = {}
for _, group in ipairs(data) do classes[#classes + 1] = group.class end
assert(table.concat(classes, ",") == "Combat,Piloting,Bounty hunting,Smuggling,Leadership,Espionage,Slicer,Medical", table.concat(classes, ","))

do -- the live practice answer (tests/fixtures/skills/practice-combat.txt): throw, blasters, vibro-blades
  local learned = { throw = true, blasters = true, ["vibro-blades"] = true, research = true, ["first aid"] = true, dodge = true }
  local groups = skillBar.bar(learned)
  assert(#groups == 2 and groups[1].class == "Combat" and groups[2].class == "Medical", "only classes with a skill the character has")
  assert(#groups[1].keys == 1 and groups[1].keys[1].id == "throw" and groups[1].keys[1].label == "THROW ▸")
  assert(groups[2].keys[1].id == "first aid" and groups[2].keys[1].label == "FIRST AID ▸", "an argument: a ▸ key")
  assert(groups[1].id == "combat" and groups[2].id == "medical")
  print("PASS: the bar holds the learned live-use skills by class; passives, weapons and research stay out")
end

do -- a click: the command, sent or prefilled for its argument; only a learned bar skill
  local learned = { kick = true, throw = true, ["first aid"] = true }
  assert(skillBar.press(learned, "kick").send == "kick")
  assert(skillBar.press(learned, "throw").prefill == "throw ")
  assert(skillBar.press(learned, "first aid").prefill == "first ")
  assert(skillBar.press(learned, "bash") == nil, "not learned")
  assert(skillBar.press(learned, "dodge") == nil and skillBar.press(nil, "kick") == nil)
  assert(#skillBar.bar(nil) == 0 and #skillBar.bar({}) == 0, "practice not read yet: no bar")
  local learnedAll = { ["bounty hunting"] = true, track = true }
  assert(skillBar.bar(learnedAll)[1].id == "bounty_hunting")
  print("PASS: a skill key sends its command, or prefills it when it needs a target")
end

do -- Live 2026-12-08: BEG showed in the cockpit. A skill shows only where it is used:
  -- character skills on the ground (combat also aboard in a fight), ship skills aboard,
  -- flight skills in space at the controls, hover FLY at the controls off space.
  local learned = { beg = true, kick = true, dock = true, fly = true, hijack = true, ["first aid"] = true, showclan = true, jam = true }
  local function ids(here)
    local out = {}
    for _, group in ipairs(skillBar.bar(learned, here)) do
      for _, key in ipairs(group.keys) do out[#out + 1] = key.id end
    end
    return table.concat(out, ",")
  end
  local ground = { place = "ground" }
  local docked = { place = "ship", piloting = true, space = false }
  local flying = { place = "ship", piloting = true, space = true }
  local fight = { place = "ship", piloting = false, space = true, combat = true }
  assert(ids(ground) == "kick,beg,showclan,first aid", ids(ground))
  assert(ids(docked) == "fly,hijack,showclan,first aid", ids(docked))
  assert(ids(flying) == "dock,hijack,showclan,jam,first aid", ids(flying))
  assert(ids(fight) == "kick,hijack,showclan,first aid", ids(fight))
  assert(ids(nil) == "kick,dock,fly,beg,hijack,showclan,jam,first aid", "no place known: every learned skill")
  assert(skillBar.press(learned, "beg", flying) == nil, "not usable here: the key does nothing")
  assert(skillBar.press(learned, "beg", ground).prefill == "beg ")
  print("PASS: a skill key shows only where the skill is used")
end
