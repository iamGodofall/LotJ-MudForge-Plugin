-- Combat statistics (HUD-03). Pure. Ported from the upstream
-- LotJCommunity/LOTJ-Mudlet-Scripts combatstats.mpackage:
--   a hit given adds an attack, a hit and its damage; a miss adds an attack;
--   dodges and hits taken are counted; damage taken is the sum of HP drops
--   between vitals readings (upstream's prompt trigger). Divisions upstream
--   could make by zero show "0" instead.
-- States are never changed in place: every call returns a new state.

local COUNTS = { "damage", "attacks", "hitsGiven", "misses", "hitsTaken", "dodges", "damageTaken" }

local function empty()
  local state = {}
  for _, key in ipairs(COUNTS) do state[key] = 0 end
  return state
end

local function copy(state)
  local out = {}
  for key, value in pairs(state) do out[key] = value end
  return out
end

local EFFECTS = {
  hit = function(state, event)
    state.attacks, state.hitsGiven = state.attacks + 1, state.hitsGiven + 1
    if type(event.damage) == "number" then state.damage = state.damage + event.damage end
  end,
  miss = function(state) state.attacks, state.misses = state.attacks + 1, state.misses + 1 end,
  dodge = function(state) state.dodges = state.dodges + 1 end,
  hit_taken = function(state) state.hitsTaken = state.hitsTaken + 1 end,
}

-- record(state, event): event is a combat-line classification (or nil).
local function record(state, event)
  local effect = type(event) == "table" and EFFECTS[event.kind]
  if not effect then return state end
  local out = copy(state)
  effect(out, event)
  return out
end

-- vitals(state, hp): the first reading is the baseline; later drops add to damageTaken.
local function vitals(state, hp)
  if type(hp) ~= "number" then return state end
  local out = copy(state)
  if out.lastHp and hp < out.lastHp then out.damageTaken = out.damageTaken + (out.lastHp - hp) end
  out.lastHp = hp
  return out
end

-- forget(state): drop the HP baseline (disconnect), keep the counts.
local function forget(state)
  local out = copy(state)
  out.lastHp = nil
  return out
end

local function ratio(numerator, denominator, suffix)
  if denominator == 0 then return "0" end
  return ("%.2f"):format(numerator / denominator) .. (suffix or "")
end

local function view(state)
  local avgDamage = "0"
  if state.attacks > 0 then avgDamage = ratio(state.damage, state.hitsGiven) end
  local accuracy = "0"
  if state.attacks > 0 then accuracy = ratio(state.hitsGiven * 100, state.attacks, "%") end
  local dodgeRate = "0"
  if state.dodges > 0 then dodgeRate = ratio(state.dodges * 100, state.hitsTaken + state.dodges, "%") end
  local avgTaken = "0"
  if state.damageTaken > 0 then avgTaken = ratio(state.damageTaken, state.hitsTaken) end
  return {
    damageDealt = state.damage, attacks = state.attacks, hitsGiven = state.hitsGiven, misses = state.misses,
    hitsTaken = state.hitsTaken, dodges = state.dodges, damageTaken = state.damageTaken,
    avgDamage = avgDamage, accuracy = accuracy, dodgeRate = dodgeRate, avgTaken = avgTaken,
  }
end

-- lines(view, t): the upstream "combatstats print" text, without colours;
-- t(key, vars, default) (I18N-02, optional) gives each label in the player's language.
local LINES = {
  { "damageDealt", "Damage       = " }, { "attacks", "Attacks      = " }, { "hitsGiven", "Hits given   = " },
  { "misses", "Misses       = " }, { "damageTaken", "Damage taken = " }, { "hitsTaken", "Hits taken   = " },
  { "dodges", "Dodges       = " }, { "avgDamage", "Average damage = " }, { "accuracy", "Accuracy = " },
  { "dodgeRate", "Dodge rate = " }, { "avgTaken", "Avdam taken = " },
}
local function lines(v, t)
  local function label(key, default) return t and t(key, nil, default) or default end
  local out = { label("combat.raw", "Raw data:") }
  for _, line in ipairs(LINES) do out[#out + 1] = label("combat.line." .. line[1], line[2]) .. v[line[1]] end
  return out
end

return { empty = empty, record = record, vitals = vitals, forget = forget, view = view, lines = lines }
