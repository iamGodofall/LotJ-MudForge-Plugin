-- Skills bar (DECK-27): the live-use skills a character has, by class. Pure.
-- data: src/domain/skill-bar-data.lua (generated from LotJ's `slist all` and
-- the help syntax: which skills are typed live, their class and command).
-- learned: the set of skill names the `practice` answer gives (lower case),
-- from src/application/game-state.lua. Nothing here is per character.
--
-- Where a skill is used (live 2026-12-08: BEG showed in the cockpit), by class,
-- with the skills whose help says otherwise. here = { place, piloting, space, combat }
-- from the deck's context; with no here every learned skill shows.
--   ground: off a ship   fight: off a ship, or aboard in a fight   any: anywhere
--   ship: aboard   space: aboard, at the controls, in space   pilot: at the controls, off space
local WHERE_CLASS = { ["Combat"] = "fight", ["Piloting"] = "space", ["Bounty hunting"] = "ground",
  ["Smuggling"] = "ground", ["Leadership"] = "ground", ["Espionage"] = "ground", ["Slicer"] = "any", ["Medical"] = "any" }
local WHERE_SKILL = {
  fly = "pilot",              -- HELP FLY: Launch Hover / Fly <Direction> / Land (a hover vehicle)
  hijack = "ship", pirateship = "ship", sabotage = "ship",
  fakesignal = "space", jam = "space", matchvector = "space",
  broadcast = "any",
}
local function usable(where, here)
  if type(here) ~= "table" then return true end
  local aboard = here.place == "ship"
  if where == "ground" then return not aboard end
  if where == "fight" then return not aboard or here.combat == true end
  if where == "ship" then return aboard end
  if where == "space" then return aboard and here.piloting == true and here.space == true end
  if where == "pilot" then return aboard and here.piloting == true and here.space ~= true end
  return true
end

local function new(data)
  local byName, whereOf = {}, {}
  for _, group in ipairs(data) do
    for _, skill in ipairs(group.skills) do
      byName[skill.name] = skill
      whereOf[skill.name] = WHERE_SKILL[skill.name] or WHERE_CLASS[group.class] or "any"
    end
  end
  local api = {}

  -- bar(learned, here) -> { { id, class, keys = { { id, label } } } }, slist's order:
  -- the learned skills usable here.
  function api.bar(learned, here)
    local out = {}
    if type(learned) ~= "table" then return out end
    for _, group in ipairs(data) do
      local keys = {}
      for _, skill in ipairs(group.skills) do
        if learned[skill.name] and usable(whereOf[skill.name], here) then keys[#keys + 1] = { id = skill.name, label = skill.name:upper() .. (skill.arg and " ▸" or "") } end
      end
      if #keys > 0 then out[#out + 1] = { id = group.class:lower():gsub(" ", "_"), class = group.class, keys = keys } end
    end
    return out
  end

  -- press(learned, id, here) -> { send } or { prefill }; nil for a skill not on the bar here.
  function api.press(learned, id, here)
    local skill = byName[id]
    if not skill or type(learned) ~= "table" or not learned[id] or not usable(whereOf[id], here) then return nil end
    if skill.arg then return { prefill = skill.command .. " " } end
    return { send = skill.command }
  end
  return api
end

return { new = new }
