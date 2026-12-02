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
  aboard = "SÓ A BORDO DE UMA NAVE",
  piloting = "SÓ NO ASSENTO DO PILOTO",
  space = "SÓ PILOTANDO NO ESPAÇO",
}

-- ship(packet, previous): the state after one Ship.Info packet.
local function ship(packet, previous)
  if type(packet) ~= "table" or next(packet) == nil then return { aboard = false } end
  local last = previous and previous.aboard and previous or {}
  local piloting = last.piloting == true
  if packet.piloting ~= nil then piloting = packet.piloting == true end
  return { aboard = true, piloting = piloting, space = packet.posX ~= nil or last.space == true }
end

-- offShip(room, state): LotJ sends no Ship.Info when you leave a ship (seen
-- live 2026-12-02: boarding and `leave` sent none). A ship's rooms carry no
-- planet in Room.Info, so a room with one while the state says aboard means
-- you are off the ship.
local function offShip(room, state)
  if type(room) ~= "table" or type(state) ~= "table" or state.aboard ~= true then return false end
  return type(room.planet) == "string" and room.planet ~= ""
end

-- onShip(room, state): boarding sends no Ship.Info either. A named room
-- without a planet is a ship's room (live: the Z-95 cockpit), so you are
-- aboard; the next Ship.Info fills in the rest.
local function onShip(room, state)
  if type(room) ~= "table" or type(room.name) ~= "string" or room.name == "" then return false end
  if type(state) == "table" and state.aboard == true then return false end
  return room.planet == nil or room.planet == ""
end

local function reason(need, state)
  if not state then return nil end
  if not state.aboard then return REASONS.aboard end
  if need == "aboard" then return nil end
  if not state.piloting then return REASONS.piloting end
  if need == "space" and not state.space then return REASONS.space end
  return nil
end

-- gates(station, keys, state): { { index = i, reason = "..." } } for the blocked keys.
local function gates(station, keys, state)
  local needs, out = NEEDS[station] or {}, {}
  for index, key in ipairs(keys or {}) do
    local why = needs[key.label] and reason(needs[key.label], state) or nil
    -- Never append nil: MudForge's Lua can keep the hole, which reaches a widget as null.
    if why then out[#out + 1] = { index = index, reason = why } end
  end
  return out
end

-- uses(station): does this station have gated keys?
local function uses(station) return NEEDS[station] ~= nil end

return { ship = ship, offShip = offShip, onShip = onShip, gates = gates, uses = uses, REASONS = REASONS }
