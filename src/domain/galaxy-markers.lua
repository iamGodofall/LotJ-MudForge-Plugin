-- Local galaxy markers (GAL-01). Pure. Ported from the upstream lotj-mudlet-ui
-- `gmap` aliases (src/aliases/galaxy-map, galaxy-map.lua addManualSystem /
-- removeManualSystem / clearManualSystems): the player adds a named point at
-- galactic X/Y, lists, removes or clears them. Adding an existing name moves it.
-- Nothing here is sent to the game. Markers are a list sorted by name.

local USAGE = {
  'gmap add "<name>" <x> <y>   add or move a marker (gmap add "Unknown System" -50 75)',
  "gmap list                   list your markers",
  'gmap remove "<name>"        remove a marker',
  "gmap clear                  remove every marker",
}

local function copy(markers)
  local out = {}
  for _, m in ipairs(type(markers) == "table" and markers or {}) do
    if type(m) == "table" and type(m.name) == "string" and tonumber(m.x) and tonumber(m.y) then
      out[#out + 1] = { name = m.name, x = tonumber(m.x), y = tonumber(m.y) }
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

local function find(markers, name)
  for index, m in ipairs(markers) do
    if m.name:lower() == name:lower() then return index end
  end
end

-- '"Unknown System" -50 75' or 'Unknown System -50 75' -> name, x, y
local function addArgs(rest)
  local pattern = rest:sub(1, 1) == '"' and '^"([^"]+)"%s+(%S+)%s+(%S+)$' or "^(.-)%s+(%S+)%s+(%S+)$"
  local name, x, y = rest:match(pattern)
  return name, tonumber(x), tonumber(y)
end

local function unquote(text) return text:match('^"(.*)"$') or text end

local function format(n) return n == math.floor(n) and ("%d"):format(n) or tostring(n) end

-- command(markers, args): next markers (nil when unchanged), lines to print.
-- t(key, vars, default) (I18N-02, optional) says the lines in the player's language.
local function command(markers, args, t)
  -- say(key, default, vars): the text in the player's language (t, I18N-02), else the English here.
  local function say(key, default, vars)
    if t then return t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end

  markers = copy(markers)
  local text = tostring(args or ""):match("^%s*(.-)%s*$")
  local verb, rest = text:match("^(%S+)%s*(.-)$")
  verb = verb and verb:lower()
  if verb == "add" then
    local name, x, y = addArgs(rest)
    if not name or name == "" or not x or not y then return nil, { say("gmap.usage.add", "usage: %{usage}", { usage = USAGE[1] }) } end
    local index = find(markers, name)
    local moved = index ~= nil
    if moved then table.remove(markers, index) end
    markers[#markers + 1] = { name = name, x = x, y = y }
    return copy(markers), { say(moved and "gmap.moved" or "gmap.added", moved and "marker moved: %{name} (%{x}, %{y})"
      or "marker added: %{name} (%{x}, %{y})", { name = name, x = format(x), y = format(y) }) }
  elseif verb == "list" then
    if #markers == 0 then return nil, { say("gmap.none", "no markers") } end
    local lines = {}
    for _, m in ipairs(markers) do lines[#lines + 1] = m.name .. " (" .. format(m.x) .. ", " .. format(m.y) .. ")" end
    return nil, lines
  elseif verb == "remove" then
    local name = unquote(rest)
    local index = name ~= "" and find(markers, name)
    if not index then return nil, { say("gmap.notFound", "marker not found: %{name}", { name = name }) } end
    local removed = table.remove(markers, index)
    return markers, { say("gmap.removed", "marker removed: %{name}", { name = removed.name }) }
  elseif verb == "clear" then
    if #markers == 0 then return nil, { say("gmap.none", "no markers") } end
    return {}, { say(#markers == 1 and "gmap.cleared.one" or "gmap.cleared", #markers == 1 and "%{count} marker removed"
      or "%{count} markers removed", { count = #markers }) }
  end
  if not t then return nil, USAGE end
  local lines = {}
  for i, line in ipairs(USAGE) do lines[i] = say("gmap.help." .. i, line) end
  return nil, lines
end

-- remove(markers, name): next markers, or nil when the name is unknown.
local function remove(markers, name)
  markers = copy(markers)
  local index = type(name) == "string" and find(markers, name)
  if not index then return nil end
  table.remove(markers, index)
  return markers
end

return { command = command, remove = remove, load = copy, USAGE = USAGE }
