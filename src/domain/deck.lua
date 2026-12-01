-- The fixed deck (base UI): what the player's screen shows right now. Pure.
-- Follows the Figma "05 · Consoles por tema" console (neutral frame 15:687,
-- Empire 14:418): a room CRT, the game terminal in the middle under a strip
-- of station screens, flight instruments and the target lock on the right,
-- channel keys with the chat log, quick commands with the command slot,
-- and status lights with the vitals line along the bottom.
--
-- Only what matters now is shown: the right column (instruments and target
-- lock) and the ship quick keys exist only aboard a ship; on the ground the
-- terminal takes that space and the quick keys are ground commands.

-- Quick command keys. Every command is a LotJ help topic
-- (docs/reference/lotj-commands.json); none takes an argument.
local QUICK = {
  ship = {
    { id = "radar", label = "RADAR", command = "radar", color = "amber" },
    { id = "proximity", label = "PROX", command = "proximity", color = "amber" },
    { id = "chaff", label = "CHAFF", command = "chaff", color = "amber" },
    { id = "launch", label = "LAUNCH", command = "launch", color = "green", needs = "pilotDocked" },
    { id = "land", label = "LAND", command = "land", color = "green", needs = "space" },
    { id = "autopilot", label = "AUTOPLT", command = "autopilot", color = "blue", needs = "piloting" },
  },
  ground = {
    { id = "look", label = "LOOK", command = "look", color = "white" },
    { id = "inventory", label = "INV", command = "inventory", color = "white" },
    { id = "equipment", label = "EQUIP", command = "equipment", color = "white" },
    { id = "score", label = "SCORE", command = "score", color = "amber" },
    { id = "who", label = "WHO", command = "who", color = "blue" },
  },
}

local CHANNELS = { "all", "local", "commnet", "clan", "ooc", "tell" }

-- context(state): "ship" aboard a ship, else "ground"; combat while an opponent is known.
-- state: { ship = { aboard, piloting, space } | nil, enemy = view | nil }
local function context(state)
  state = state or {}
  local ship = state.ship
  return {
    place = ship and ship.aboard and "ship" or "ground",
    space = ship ~= nil and ship.space == true,
    piloting = ship ~= nil and ship.piloting == true,
    combat = state.enemy ~= nil,
  }
end

local function available(key, now)
  if key.needs == "piloting" then return now.piloting end
  if key.needs == "space" then return now.space end
  if key.needs == "pilotDocked" then return now.piloting and not now.space end
  return true
end

-- quickKeys(now): the keys for this context, each { id, label, command, color, dark }.
-- A dark key stays visible (the console does not move) but sends nothing.
local function quickKeys(now)
  local out = {}
  for _, key in ipairs(QUICK[now.place] or QUICK.ground) do
    out[#out + 1] = { id = key.id, label = key.label, command = key.command, color = key.color,
      dark = not available(key, now) }
  end
  return out
end

-- command(now, id): the command a quick key sends, or nil when it is dark or unknown.
local function command(now, id)
  for _, key in ipairs(quickKeys(now)) do
    if key.id == id then return (not key.dark) and key.command or nil end
  end
  return nil
end

-- lights(state): status lights, lit only from GMCP or confirmed game text.
-- state: { ship, shipHud, flight = { hyperReady, chaff }, target = { status } }
local function lights(state)
  state = state or {}
  local hud, flight, target = state.shipHud, state.flight or {}, state.target or {}
  local hull = hud and hud.gauges and hud.gauges[2]
  local shield = hud and hud.gauges and hud.gauges[1]
  return {
    { id = "shields", label = "SHIELDS UP", color = "green", on = shield ~= nil and (shield.pct or 0) > 0 },
    { id = "hull", label = "HULL <50%", color = "amber", on = hull ~= nil and hull.pct ~= nil and hull.pct < 50 },
    { id = "hyper", label = "HYPER READY", color = "amber", on = flight.hyperReady == true },
    { id = "chaff", label = "CHAFF", color = "amber", on = flight.chaff == true },
    { id = "target", label = "TARGET SENT", color = "red", on = target.status == "sent" },
  }
end

-- vitals(view, shipHud): the vitals line(s) under the status lights.
local function vitals(view, hud)
  local lines = {}
  if view then
    local parts = {}
    if view.hp and view.hp.text ~= "" then parts[#parts + 1] = "HP " .. view.hp.text end
    if view.move and view.move.text ~= "" then parts[#parts + 1] = "MV " .. view.move.text end
    if view.force and view.force.text ~= "" then parts[#parts + 1] = "FORCE " .. view.force.text end
    if #parts > 0 then lines[#lines + 1] = table.concat(parts, "   ") end
  end
  if hud then
    local parts = {}
    for _, gauge in ipairs(hud.gauges or {}) do
      if gauge.text ~= "N/A" then parts[#parts + 1] = gauge.label .. " " .. gauge.text end
    end
    if hud.speed and hud.speed ~= "Sp: N/A" then parts[#parts + 1] = hud.speed end
    if #parts > 0 then lines[#lines + 1] = "SHIP · " .. table.concat(parts, " · ") end
  end
  return lines
end

-- channel(name): the bottom-deck channel a chat message belongs to ("all" when unknown).
local function channel(name)
  for _, known in ipairs(CHANNELS) do
    if known == name then return name end
  end
  return "all"
end

return {
  QUICK = QUICK, CHANNELS = CHANNELS,
  context = context, quickKeys = quickKeys, command = command, lights = lights, vitals = vitals,
  channel = channel,
}
