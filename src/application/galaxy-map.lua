-- Galaxy map use case (GAL-02, GAL-03).
-- Ports: rules (src/domain/galaxy-systems.lua), public (src/domain/public-galaxy.lua),
-- publishSystems(list), publishPlanet(name|nil), send(command) -> boolean.
--   GAL-02: systems come from Galaxy.Systems (public catalogue until it arrives);
--           Room.Info.planet marks the planet the player is on.
--   GAL-03: a right-click menu id sends `calculate 'X Y'` or `showplanet "P" ...`
--           only when it belongs to a system on the current map.

local function new(ports)
  local list, commands, planet = {}, {}, nil

  local function load(systems)
    list, commands = systems, {}
    for _, system in ipairs(systems) do
      for _, item in ipairs(system.menu) do commands[item.id] = item.command end
    end
  end
  load(ports.rules.catalogue(ports.public))

  local function observe(data)
    local systems = ports.rules.parse(data)
    if #systems == 0 then return false end
    load(systems)
    ports.publishSystems(list)
    return true
  end

  local function observeRoom(data)
    if type(data) ~= "table" then return false end
    local current = data.planet ~= "" and data.planet or nil
    if current == planet then return false end
    planet = current
    ports.publishPlanet(planet)
    return true
  end

  local function choose(id)
    local command = id ~= nil and commands[id]
    if not command then return false end
    return ports.send(command) == true
  end

  return {
    observe = observe, observeRoom = observeRoom, choose = choose,
    systems = function() return list end, planet = function() return planet end,
  }
end

return { new = new }
