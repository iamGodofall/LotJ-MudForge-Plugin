-- Opponent panel rules (HUD-04). Pure. The opponent comes from
-- vitals-hud.enemy() (Char.Enemy, colour codes stripped with gsub('&.','')).
-- The quick actions are direct combat commands of the LotJ help reference
-- (docs/reference/lotj-commands.json, checked by tests/test_opponent_actions.py).
-- Commands that need a target keyword (kill <victim>) are left out:
-- Char.Enemy gives a display name, not a keyword the game accepts.

local ACTIONS = {
  { id = "kick", label = "Kick", command = "kick", topic = "KICK" },
  { id = "bash", label = "Bash", command = "bash", topic = "BASH" },
  { id = "disarm", label = "Disarm", command = "disarm", topic = "DISARM" },
  { id = "gouge", label = "Gouge", command = "gouge", topic = "GOUGE BLIND" },
  { id = "flurry", label = "Flurry", command = "flurry", topic = "FLURRY" },
  { id = "flee", label = "Flee", command = "flee", topic = "FLEE" },
}

local BY_ID = {}
for _, action in ipairs(ACTIONS) do BY_ID[action.id] = action end

local function band(pct)
  if pct <= 25 then return "low" end
  if pct <= 50 then return "mid" end
  return "high"
end

-- view(enemy): enemy is vitals-hud.enemy(packet) (or nil).
local function view(enemy)
  if not enemy then return { visible = false } end
  return { visible = true, name = enemy.name, pct = enemy.pct, text = enemy.text, band = band(enemy.pct) }
end

local function command(id)
  local action = BY_ID[id]
  return action and action.command or nil
end

return { ACTIONS = ACTIONS, view = view, command = command }
