-- Galaxy systems (GAL-02, GAL-03). Pure. Ported from the upstream
-- lotj-mudlet-ui src/scripts/galaxy-map/galaxy-map.lua:
--   Galaxy.Systems is { [system] = { x, y, [planet] = { government } } };
--   a system is named after its planet (else the first word of its name),
--   coloured by that planet's government, and systems beyond +-200 are skipped;
--   its right-click menu sends `calculate 'X Y'` and, for each planet,
--   `showplanet "P"`, `showplanet "P" resources` and `showplanet "P" ai`.
-- Differences: names and planets are sorted so colours and labels are stable
-- (upstream walks pairs()), and the colour list repeats instead of running out.

local NEUTRAL = "A Neutral Government"
local GREY = "#AAAAAA"
local PALETTE = { "#56B4E9", "#009E73", "#D55E00", "#E69F00", "#F0E442", "#CC79A7" }
local LIMIT = 200

local function quoted(name) return (tostring(name):gsub('"', "")) end

local function menu(system)
  local items = { { id = "calc:" .. system.name, text = "Calculate route",
    command = ("calculate '%s %s'"):format(system.x, system.y) } }
  for _, planet in ipairs(system.planets) do
    local arg = '"' .. quoted(planet) .. '"'
    items[#items + 1] = { id = "info:" .. planet, text = planet .. " · info", command = "showplanet " .. arg }
    items[#items + 1] = { id = "res:" .. planet, text = planet .. " · resources", command = "showplanet " .. arg .. " resources" }
    items[#items + 1] = { id = "ai:" .. planet, text = planet .. " · AI", command = "showplanet " .. arg .. " ai" }
  end
  return items
end

local function byName(a, b) return a.name < b.name end

local function finish(list)
  table.sort(list, byName)
  local governments, colors = {}, {}
  for _, system in ipairs(list) do
    local government = system.government
    if government and government ~= NEUTRAL and not colors[government] then
      colors[government] = GREY
      governments[#governments + 1] = government
    end
  end
  table.sort(governments)
  for index, government in ipairs(governments) do colors[government] = PALETTE[(index - 1) % #PALETTE + 1] end
  for _, system in ipairs(list) do
    system.color = colors[system.government or NEUTRAL] or GREY
    system.menu = menu(system)
  end
  return list
end

-- parse(Galaxy.Systems packet): systems sorted by name.
local function parse(data)
  local list = {}
  if type(data) ~= "table" then return list end
  for name, raw in pairs(data) do
    local x = type(raw) == "table" and tonumber(raw.x)
    local y = type(raw) == "table" and tonumber(raw.y)
    if x and y and math.abs(x) <= LIMIT and math.abs(y) <= LIMIT then
      local planets = {}
      for key, value in pairs(raw) do
        if type(value) == "table" and value.government then planets[#planets + 1] = tostring(key) end
      end
      table.sort(planets)
      local first = planets[1]
      list[#list + 1] = {
        name = tostring(name), x = x, y = y, planets = planets,
        label = first or (tostring(name):match("[%w']+") or tostring(name)),
        government = first and tostring(raw[first].government) or NEUTRAL,
      }
    end
  end
  return finish(list)
end

-- catalogue(public): src/domain/public-galaxy.lua in the same shape, with no government.
local function catalogue(public)
  local list = {}
  for _, entry in ipairs(type(public) == "table" and public or {}) do
    local planets = {}
    for planet in tostring(entry.planets or ""):gmatch("[^,]+") do
      planets[#planets + 1] = planet:match("^%s*(.-)%s*$")
    end
    list[#list + 1] = { name = entry.name, label = entry.label, x = entry.x, y = entry.y, planets = planets }
  end
  return finish(list)
end

-- markers(list): GAL-01 local markers as map points. Their menu calculates a
-- route or deletes the marker; "delete:" ids are handled locally, never sent.
local function markers(list)
  local out = {}
  for _, m in ipairs(type(list) == "table" and list or {}) do
    local system = { name = m.name, label = m.name, x = m.x, y = m.y, planets = {}, manual = true, color = GREY }
    system.menu = menu(system)
    system.menu[#system.menu + 1] = { id = "delete:" .. m.name, text = "Delete marker" }
    out[#out + 1] = system
  end
  return out
end

return { parse = parse, catalogue = catalogue, markers = markers, NEUTRAL = NEUTRAL }
