-- Vitals and opponent HUD rules (HUD-01). Pure. Ported from the upstream
-- lotj-mudlet-ui info panel (src/scripts/info-panel/info-panel.lua):
--   gauges show value/max and are empty when max is not positive;
--   the Force gauge (mana) shows only while maxMana > 0;
--   the opponent comes from Char.Enemy, colour codes stripped, hidden without a name.
-- MudForge's onGMCPUpdate passes only the packet that arrived, so vitals are merged.

local FIELDS = { "hp", "maxHp", "move", "maxMove", "mana", "maxMana", "wimpy" }

local function clamp(value) return math.floor(math.min(100, math.max(0, value)) + 0.5) end

-- merge(last, packet): next vitals state; a non-table packet keeps the last one.
local function merge(last, packet)
  if type(packet) ~= "table" then return last end
  local state = {}
  for _, field in ipairs(FIELDS) do
    local value = packet[field]
    if value == nil and last then value = last[field] end
    state[field] = value
  end
  return state
end

local function gauge(value, max)
  if type(value) ~= "number" or type(max) ~= "number" or max <= 0 then return { text = "", pct = 0 } end
  return { text = value .. "/" .. max, pct = clamp(value / max * 100) }
end

-- view(state): hp, move, force (nil without a Force pool) and wimpyPct (nil = no tick).
local function view(state)
  if not state then return nil end
  local out = { hp = gauge(state.hp, state.maxHp), move = gauge(state.move, state.maxMove) }
  if type(state.maxMana) == "number" and state.maxMana > 0 then out.force = gauge(state.mana, state.maxMana) end
  local wimpy, maxHp = state.wimpy, state.maxHp
  if type(wimpy) == "number" and type(maxHp) == "number" and wimpy > 0 and wimpy < maxHp then
    out.wimpyPct = clamp(wimpy / maxHp * 100)
  end
  return out
end

-- enemy(packet): { name, pct, text } or nil when there is no opponent.
local function enemy(packet)
  if type(packet) ~= "table" or type(packet.name) ~= "string" then return nil end
  local name = packet.name:gsub("&.", "")
  if name == "" then name = "Current target" end
  local pct = type(packet.percent) == "number" and clamp(packet.percent) or 0
  return { name = name, pct = pct, text = name .. " - " .. pct .. "%" }
end

return { merge = merge, view = view, enemy = enemy }
