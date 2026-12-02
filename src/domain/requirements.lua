-- Action requirements: may the deck show an action right now? Pure.
-- The data is src/domain/action-requirements.lua (generated from
-- docs/ui/action-requirements.json): per action, the conditions it needs.
-- A condition reads one fact of the state (src/application/game-state.lua):
--   aboard, piloting, space, docked, wields   booleans
--   combat (combat / noCombat)                boolean
--   position (position:<p>)                   "standing" | "resting" | "sitting" | "sleeping"
--   holds (holds:<word>)                      list of carried and worn item names
--   roomFlags (roomFlag:<flag>)               set { [flag] = true }
--   exits (exit)                              number of exits
--   target                                    the locked target's name, or false
--   skills (skill:<name>)                     set { [lower-case name] = true }, from `practice`
-- A fact that is absent (nil) is unknown, and an unknown fact never hides an
-- action: allowed() is false only when a known fact fails a condition.

local function flag(name)
  return function(state) local v = state[name]; if v == nil then return nil end; return v == true end
end

-- name -> { fact, test(state, arg) -> true | false | nil }
local CONDITIONS = {
  aboard = { "aboard", flag("aboard") },
  piloting = { "piloting", flag("piloting") },
  space = { "space", flag("space") },
  docked = { "docked", flag("docked") },
  wields = { "wields", flag("wields") },
  combat = { "combat", flag("combat") },
  noCombat = { "combat", function(state) if state.combat == nil then return nil end; return state.combat ~= true end },
  position = { "position", function(state, arg) if state.position == nil then return nil end; return state.position == arg end },
  holds = { "holds", function(state, arg)
    if state.holds == nil then return nil end
    for _, name in ipairs(state.holds) do
      if (" " .. name:lower() .. " "):find("%W" .. arg .. "%W") then return true end
    end
    return false
  end },
  skill = { "skills", function(state, arg) if state.skills == nil then return nil end; return state.skills[arg] == true end },
  roomFlag = { "roomFlags", function(state, arg) if state.roomFlags == nil then return nil end; return state.roomFlags[arg] == true end },
  exit = { "exits", function(state) if state.exits == nil then return nil end; return state.exits > 0 end },
  target = { "target", function(state)
    if state.target == nil then return nil end
    return state.target == true or (type(state.target) == "string" and state.target ~= "")
  end },
}

local function parse(condition)
  local name, arg = condition:match("^([^:]+):(.+)$")
  return CONDITIONS[name or condition], arg
end

-- fact(condition): the state field a condition reads; nil for an unknown condition.
local function fact(condition)
  local spec = parse(condition)
  return spec and spec[1]
end

-- check(requires, state) -> true | false | "unknown", missing: false lists the
-- failed conditions; "unknown" lists the ones whose fact is not known yet.
local function check(requires, state)
  state = state or {}
  local failed, unknown = {}, {}
  for _, condition in ipairs(requires) do
    local spec, arg = parse(condition)
    local ok = spec and spec[2](state, arg)
    if ok == false then failed[#failed + 1] = condition end
    if ok == nil then unknown[#unknown + 1] = condition end
  end
  if #failed > 0 then return false, failed end
  if #unknown > 0 then return "unknown", unknown end
  return true, {}
end

-- new(data): the rules over one requirements table.
local function new(data)
  local actions = data.actions
  local rules = {}

  -- allowed(actionId, state): an action without an entry is "unknown", never hidden.
  function rules.allowed(id, state)
    local entry = actions[id]
    if not entry then return "unknown", {} end
    return check(entry.requires, state)
  end

  function rules.command(id)
    local entry = actions[id]
    return entry and entry.command
  end

  -- needed(): { [fact] = true } for every fact some action reads.
  function rules.needed()
    local out = {}
    for _, entry in pairs(actions) do
      for _, condition in ipairs(entry.requires) do out[fact(condition) or condition] = true end
    end
    return out
  end

  return rules
end

return { new = new, check = check, fact = fact }
