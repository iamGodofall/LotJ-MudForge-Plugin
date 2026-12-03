-- Flight gates (NAV-10): which flight keys of the station consoles make sense
-- in the ship state GMCP reports. Pure. The state comes from Ship.Info, the
-- fields upstream lotj-mudlet-ui reads:
--   aboard   = the packet has fields (an empty Ship.Info means not on a ship)
--   piloting = Ship.Info.piloting is true (upstream lights the pilot icon on it)
--   space    = Ship.Info.posX has been seen (upstream shows coordinates only then)
-- A packet that leaves a field out keeps the last value. A stale value can only
-- leave a key usable (the game then answers), never block one: no key needs
-- "not in space", and an empty packet or a disconnect clears everything.
-- With no packet yet nothing is blocked: an unknown state never hides a key.

local NEEDS = {
  pilot = { LAUNCH = "piloting", LAND = "space", COURSE = "space", SPEED = "space", FACE = "space",
    MATCHVECTOR = "space", AUTOPILOT = "piloting" },
  nav = { CALCULATE = "space", RADAR = "aboard", PROXIMITY = "aboard" },
}

local REASONS = {
  aboard = "ONLY ABOARD A SHIP",
  piloting = "ONLY IN THE PILOT'S SEAT",
  space = "ONLY WHILE FLYING IN SPACE",
}

-- ship(packet, previous): the state after one Ship.Info packet.
local function ship(packet, previous)
  if type(packet) ~= "table" or next(packet) == nil then return { aboard = false } end
  local last = previous and previous.aboard and previous or {}
  local piloting = last.piloting == true
  if packet.piloting ~= nil then piloting = packet.piloting == true end
  local space = packet.posX ~= nil or last.space == true
  if packet.landed then space = false end
  return { aboard = true, piloting = piloting, space = space }
end

-- signal(event, state): LotJ sends no Ship.Info when you board, leave or land
-- (seen live 2026-12-02), so the game's own lines stand in for it: the
-- Ship.Info packet the flight-events event implies, or nil.
--   leftShip -> {} (off the ship)   boarded -> { boarded = true } (aboard)
--   landed   -> { landed = true } (aboard, no longer in space)
local function signal(event, state)
  local aboard = type(state) == "table" and state.aboard == true
  if event == "leftShip" then return aboard and {} or nil end
  if event == "boarded" then return not aboard and { boarded = true } or nil end
  if event == "landed" then return aboard and { landed = true } or nil end
  return nil
end

-- missing(need, state): the REASONS key the state lacks for the need, or nil.
local function missing(need, state)
  if not state then return nil end
  if not state.aboard then return "aboard" end
  if need == "aboard" then return nil end
  if not state.piloting then return "piloting" end
  if need == "space" and not state.space then return "space" end
  return nil
end

-- gates(station, keys, state): { { index = i, reason = "...", need = REASONS key } } for the blocked keys.
local function gates(station, keys, state)
  local needs, out = NEEDS[station] or {}, {}
  for index, key in ipairs(keys or {}) do
    local why = needs[key.label] and missing(needs[key.label], state) or nil
    -- Never append nil: MudForge's Lua can keep the hole, which reaches a widget as null.
    if why then out[#out + 1] = { index = index, reason = REASONS[why], need = why } end
  end
  return out
end

-- uses(station): does this station have gated keys?
local function uses(station) return NEEDS[station] ~= nil end

return { ship = ship, signal = signal, gates = gates, uses = uses, REASONS = REASONS }
