-- Flight gates (NAV-10): which flight keys of the station consoles make sense
-- in the ship state GMCP reports. Pure. The state comes from each Ship.Info
-- packet, read whole as upstream lotj-mudlet-ui reads gmcp.Ship.Info:
--   aboard   = the packet has fields (an empty Ship.Info means not on a ship)
--   piloting = Ship.Info.piloting is true (upstream lights the pilot icon on it)
--   space    = Ship.Info.posX is present (upstream shows coordinates only then)
-- With no packet yet nothing is blocked: an unknown state never hides a key.

local NEEDS = {
  pilot = { LAUNCH = "landed", LAND = "space", COURSE = "space", SPEED = "space", FACE = "space",
    MATCHVECTOR = "space", AUTOPILOT = "piloting" },
  nav = { CALCULATE = "space", RADAR = "aboard", PROXIMITY = "aboard" },
}

local REASONS = {
  aboard = "SÓ A BORDO DE UMA NAVE",
  piloting = "SÓ NO ASSENTO DO PILOTO",
  space = "SÓ PILOTANDO NO ESPAÇO",
  landed = "SÓ PILOTANDO EM SOLO",
}

-- ship(packet): the state one Ship.Info packet describes.
local function ship(packet)
  if type(packet) ~= "table" or next(packet) == nil then return { aboard = false } end
  return { aboard = true, piloting = packet.piloting == true, space = packet.posX ~= nil }
end

local function reason(need, state)
  if not state then return nil end
  if not state.aboard then return REASONS.aboard end
  if need == "aboard" then return nil end
  if not state.piloting then return REASONS.piloting end
  if need == "space" and not state.space then return REASONS.space end
  if need == "landed" and state.space then return REASONS.landed end
  return nil
end

-- gates(station, keys, state): { { index = i, reason = "..." } } for the blocked keys.
local function gates(station, keys, state)
  local needs, out = NEEDS[station] or {}, {}
  for index, key in ipairs(keys or {}) do
    local why = needs[key.label] and reason(needs[key.label], state) or nil
    out[#out + 1] = why and { index = index, reason = why } or nil
  end
  return out
end

-- uses(station): does this station have gated keys?
local function uses(station) return NEEDS[station] ~= nil end

return { ship = ship, gates = gates, uses = uses, REASONS = REASONS }
