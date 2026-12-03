-- Ship HUD rules (SHIP-01). Pure. Ported from the upstream lotj-mudlet-ui info
-- panel (src/scripts/info-panel/info-panel.lua): shield, hull and energy
-- gauges, `Sp: speed/maxSpeed` (N/A without maxSpeed) and a pilot light lit by
-- Ship.Info.piloting. MudForge's onGMCPUpdate passes only the packet that
-- arrived, so fields are merged; an empty packet means the player left the ship.

local FIELDS = { "shield", "maxShield", "hull", "maxHull", "energy", "maxEnergy",
  "piloting", "speed", "maxSpeed", "posX", "posY", "posZ" }
local GAUGES = {
  { id = "shield", label = "SH", value = "shield", max = "maxShield" },
  { id = "hull", label = "HL", value = "hull", max = "maxHull" },
  { id = "energy", label = "EN", value = "energy", max = "maxEnergy" },
}

-- merge(last, packet): next ship state, or nil when off the ship.
local function merge(last, packet)
  if type(packet) ~= "table" or next(packet) == nil then return nil end
  local state = {}
  for _, field in ipairs(FIELDS) do
    local value = packet[field]
    if value == nil and last then value = last[field] end
    state[field] = value
  end
  return state
end

local function gauge(spec, state)
  local value, max = state[spec.value], state[spec.max]
  local out = { id = spec.id, label = spec.label, text = "N/A" }
  if type(value) ~= "number" or type(max) ~= "number" then return out end
  out.text = value .. "/" .. max
  if max > 0 then out.pct = math.floor(math.min(100, math.max(0, value / max * 100)) + 0.5) end
  return out
end

-- view(state): what the ship row shows, or nil when off the ship.
local function view(state)
  if not state then return nil end
  local gauges = {}
  for _, spec in ipairs(GAUGES) do gauges[#gauges + 1] = gauge(spec, state) end
  local value = "N/A"
  if state.maxSpeed ~= nil then value = tostring(state.speed or 0) .. "/" .. tostring(state.maxSpeed) end
  -- speedValue: the number alone, for a page that labels it in the interface language.
  return { gauges = gauges, speed = "Sp: " .. value, speedValue = value, piloting = state.piloting == true }
end

return { merge = merge, view = view }
