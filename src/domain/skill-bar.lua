-- Skills bar (DECK-27): the live-use skills a character has, by class. Pure.
-- data: src/domain/skill-bar-data.lua (generated from LotJ's `slist all` and
-- the help syntax: which skills are typed live, their class and command).
-- learned: the set of skill names the `practice` answer gives (lower case),
-- from src/application/game-state.lua. Nothing here is per character.
local function new(data)
  local byName = {}
  for _, group in ipairs(data) do
    for _, skill in ipairs(group.skills) do byName[skill.name] = skill end
  end
  local api = {}

  -- bar(learned) -> { { id, class, keys = { { id, label } } } }, slist's order.
  function api.bar(learned)
    local out = {}
    if type(learned) ~= "table" then return out end
    for _, group in ipairs(data) do
      local keys = {}
      for _, skill in ipairs(group.skills) do
        if learned[skill.name] then keys[#keys + 1] = { id = skill.name, label = skill.name:upper() .. (skill.arg and " ▸" or "") } end
      end
      if #keys > 0 then out[#out + 1] = { id = group.class:lower():gsub(" ", "_"), class = group.class, keys = keys } end
    end
    return out
  end

  -- press(learned, id) -> { send } or { prefill }; nil for a skill not on the bar.
  function api.press(learned, id)
    local skill = byName[id]
    if not skill or type(learned) ~= "table" or not learned[id] then return nil end
    if skill.arg then return { prefill = skill.command .. " " } end
    return { send = skill.command }
  end
  return api
end

return { new = new }
