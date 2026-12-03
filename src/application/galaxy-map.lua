-- Galaxy map use case (GAL-01, GAL-02, GAL-03).
-- Ports: rules (src/domain/galaxy-systems.lua), public (src/domain/public-galaxy.lua),
-- publishSystems(list), publishPlanet(name|nil), send(command) -> boolean,
-- markers (src/domain/galaxy-markers.lua), load() -> saved markers, save(list) -> boolean.
--   GAL-02: systems come from Galaxy.Systems (public catalogue until it arrives);
--           Room.Info.planet marks the planet the player is on.
--   GAL-03: a right-click menu id sends `calculate 'X Y'` or `showplanet "P" ...`
--           only when it belongs to a point on the current map.
--   GAL-01: `gmap` adds, lists, removes and clears local markers, saved per
--           world; "Delete marker" in a marker's menu removes it. Never sent.

local function new(ports)
  local base, list, commands, planet = {}, {}, {}, nil
  local saved = ports.markers.load(ports.load())

  local function rebuild()
    list, commands = {}, {}
    for _, system in ipairs(base) do list[#list + 1] = system end
    for _, point in ipairs(ports.rules.markers(saved)) do list[#list + 1] = point end
    for _, system in ipairs(list) do
      for _, item in ipairs(system.menu) do commands[item.id] = item.command or false end
    end
  end
  base = ports.rules.catalogue(ports.public)
  rebuild()

  local function observe(data)
    local systems = ports.rules.parse(data)
    if #systems == 0 then return false end
    base = systems
    rebuild()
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

  -- Store and redraw changed markers; a failed save is reported to the player.
  local function keep(markers, lines)
    saved = markers
    rebuild()
    ports.publishSystems(list)
    if ports.save(saved) ~= true then
      lines[#lines + 1] = ports.t and ports.t("gmap.unsaved", nil, "not saved: the markers last only for this session")
        or "not saved: the markers last only for this session"
    end
    return lines
  end

  local function choose(id)
    local command = id ~= nil and commands[id]
    if command then return ports.send(command) == true end
    local name = command == false and tostring(id):match("^delete:(.+)$")
    local markers = name and ports.markers.remove(saved, name)
    if not markers then return false end
    keep(markers, {})
    return true
  end

  local function gmap(args)
    local markers, lines = ports.markers.command(saved, args, ports.t)
    if not markers then return lines end
    return keep(markers, lines)
  end

  return {
    observe = observe, observeRoom = observeRoom, choose = choose, gmap = gmap,
    systems = function() return list end, planet = function() return planet end,
  }
end

return { new = new }
