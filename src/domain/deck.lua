-- The fixed deck (base UI): what the player's screen shows right now. Pure.
-- Follows the accepted Figma screen "FIG-03 · Tela inteira 1440 (chão e no
-- leme)" (node 19:1870), neutral theme:
--   ground (19:1871): top status bar, left room card / exits / actions /
--     looking at, centre RP LOG, right holo map + places, bottom command bar
--     with the window dock;
--   helm (19:2044): top ship bar, left station tabs / pilot keys / calculate /
--     ship systems / crew / autopilot config, centre RP LOG (same place),
--     right radar 3D + target and weapons, bottom command bar.
-- Only data the game gives is drawn: a panel without a source shows its
-- empty state, never invented values.
--
-- Key colours follow the Figma key caps: amber (act), blue (toggle/info),
-- green (clan/ok), red (weapons/danger), off (unlit, dark when unavailable).
-- A key with `prefill` puts "<command> " in the command bar for its
-- argument (the ▸ keys); a key with `command` sends it at once.

-- Every command is a LotJ help topic (docs/reference/lotj-commands.json).
local ACTIONS = {
  { id = "search", label = "SEARCH", command = "search", color = "amber" },
  { id = "scan", label = "SCAN ▸", prefill = "scan", color = "amber" },
  { id = "rest", label = "SIT/REST", command = "rest", color = "blue" },
  { id = "follow", label = "FOLLOW▸", prefill = "follow", color = "amber" },
}

local LOOK_KEYS = {
  { id = "sayto", label = "SAYTO ▸", prefill = "sayto", color = "amber" },
  { id = "tell", label = "TELL ▸", prefill = "tell", color = "blue" },
  { id = "give", label = "GIVE ▸", prefill = "give", color = "amber" },
  { id = "more", label = "MORE", color = "off" },
}

local STATIONS = {
  { id = "pilot", label = "PILOT" },
  { id = "nav", label = "NAV", open = "nav" },
  { id = "arms", label = "ARMS" },
  { id = "eng", label = "ENG", open = "systems" },
  { id = "more", label = "MORE ▾" },
}

local PILOT = {
  { id = "launch", label = "LAUNCH ▸", hint = "orbit·hover·abort", prefill = "launch", color = "amber", needs = "pilotDocked" },
  { id = "land", label = "LAND ▸", hint = "pad · bay", prefill = "land", color = "amber", needs = "space" },
  { id = "face", label = "FACE", hint = "<ship>", prefill = "face", color = "amber", needs = "piloting" },
  { id = "course", label = "COURSE ▸", hint = "x y z · relative · AWAY", prefill = "course", color = "amber",
    needs = "piloting", wide = true },
  { id = "speed", label = "SPEED", prefill = "speed", color = "amber", needs = "piloting" },
  { id = "autopilot", label = "AUTOPILOT", command = "autopilot", color = "blue", needs = "piloting" },
  { id = "autotrack", label = "AUTOTRACK", command = "autotrack", color = "blue", needs = "piloting" },
  { id = "aconfig", label = "ACONFIG ▸", hint = "11 options", command = "aconfig", color = "amber" },
}

-- Helm extras outside the pilot key grid: the CALCULATE box (20:2073).
local HELM = {
  { id = "calculate", label = "CALCULATE ▸", prefill = "calculate", color = "amber", needs = "piloting" },
}

-- Radar row keys under the contacts (20:2244).
local RADAR = {
  { id = "radar", label = "RADAR", command = "radar", color = "amber" },
  { id = "proximity", label = "PROX", command = "proximity", color = "amber" },
  { id = "chaff", label = "CHAFF", command = "chaff", color = "amber", needs = "space" },
}

local WEAPONS = { "laser", "missile", "torpedo" }
local DIRECTIONS = { north = "N", northeast = "NE", northwest = "NW", east = "E", west = "W", south = "S",
  southeast = "SE", southwest = "SW", up = "UP", down = "DOWN" }

-- RP LOG filter keys (Figma 19:1931). `channel` is the chat-line channel a
-- key shows; a key without one has no source yet and stays dark.
local FILTERS = {
  { id = "all", label = "ALL", color = "amber" },
  { id = "local", label = "SAY", color = "amber" },
  { id = "emote", label = "EMOTE", color = "amber", dark = true },
  { id = "tell", label = "TELL", color = "blue" },
  { id = "clan", label = "CLAN", color = "green" },
  { id = "ship", label = "SHIP", color = "red", dark = true },
  { id = "commnet", label = "CN0", color = "blue" },
  { id = "ooc", label = "OOC", color = "blue" },
}
local CHANNELS = { "all", "local", "tell", "clan", "commnet", "ooc" }
local TAGS = { ["local"] = "SAY", tell = "TELL", clan = "CLAN", commnet = "CN", ooc = "OOC" }

-- Command bar modes (TAB cycles): the prefix each puts before the typed text.
local MODES = {
  { id = "cmd", label = "CMD", prefix = "" },
  { id = "say", label = "SAY", prefix = "say " },
  { id = "emote", label = "EMOTE", prefix = "emote " },
  { id = "ooc", label = "OOC", prefix = "ooc " },
}

-- context(state): "ship" aboard a ship (the helm screen), else "ground";
-- combat while an opponent is known.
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

local function keyList(list, now)
  local out = {}
  for _, key in ipairs(list) do
    out[#out + 1] = { id = key.id, label = key.label, hint = key.hint, color = key.color, wide = key.wide == true,
      dark = (not available(key, now)) or (key.command == nil and key.prefill == nil) }
  end
  return out
end

-- keys(now): the left panel keys for this context.
local function keys(now)
  if now.place == "ship" then return keyList(PILOT, now) end
  return keyList(ACTIONS, now)
end

-- lookKeys(now): the LOOKING AT keys (a ▸ key puts its command in the bar).
local function lookKeys(now)
  return keyList(LOOK_KEYS, now)
end

-- radarKeys(now): RADAR · PROX · CHAFF under the contacts.
local function radarKeys(now)
  return keyList(RADAR, now)
end

-- helmKeys(now): the keys of the CALCULATE box.
local function helmKeys(now)
  return keyList(HELM, now)
end

local BY_ID = {}
for _, list in ipairs({ ACTIONS, LOOK_KEYS, PILOT, HELM, RADAR }) do
  for _, key in ipairs(list) do BY_ID[key.id] = key end
end

local function find(id)
  return BY_ID[id]
end

-- press(now, id, arg): what a key does now: { send = command } or
-- { prefill = "command " }; nil when it is dark or unknown. `arg` (a name
-- from the looking-at panel) completes a prefill.
local function press(now, id, arg)
  local key = find(id)
  if not key or not available(key, now) then return nil end
  if key.command then return { send = key.command } end
  if not key.prefill then return nil end
  local text = key.prefill .. " "
  if type(arg) == "string" and arg:match("%S") then text = text .. arg .. " " end
  return { prefill = text }
end

local function speedOf(hud)
  local speed, max = tostring(hud and hud.speed or ""):match("^Sp: (%-?%d+)/(%d+)")
  if not speed then return nil end
  speed, max = tonumber(speed), tonumber(max)
  return { value = speed, pct = max > 0 and math.floor(math.min(100, math.max(0, speed / max * 100)) + 0.5) or 0 }
end

local function gaugeById(hud, id)
  for _, gauge in ipairs(hud and hud.gauges or {}) do
    if gauge.id == id then return gauge end
  end
  return nil
end

-- top(now, state): the 32 px status bar. Ground: HP / MV / FORCE with bars;
-- helm: HULL / SHLD / FUEL bars, SPD and the hyperspace light.
-- state: { vitals = vitals-hud view, shipHud = ship-hud view, flight = { hyperReady } }
local function top(now, state)
  state = state or {}
  local items = {}
  if now.place == "ship" then
    local hud = state.shipHud
    for _, spec in ipairs({ { "hull", "HULL", "green" }, { "shield", "SHLD", "amber" }, { "energy", "FUEL", "amber" } }) do
      local gauge = gaugeById(hud, spec[1])
      local level = gauge and gauge.pct
      if level then items[#items + 1] = { label = spec[2] .. " " .. level .. "%", pct = level, color = spec[3] } end
    end
    local speed = speedOf(hud)
    if speed then items[#items + 1] = { label = "SPD " .. speed.value } end
    if state.flight and state.flight.hyperReady then items[#items + 1] = { label = "● HYPER READY", color = "amber", light = true } end
    return { title = "AT HELM", items = items }
  end
  local vitals = state.vitals or {}
  for _, spec in ipairs({ { "hp", "HP", "green" }, { "move", "MV", "amber" }, { "force", "FORCE", "blue" } }) do
    local gauge = vitals[spec[1]]
    local text = gauge and gauge.text ~= "" and gauge.text
    if text then items[#items + 1] = { label = spec[2] .. " " .. text, pct = gauge.pct or 0, color = spec[3] } end
  end
  return { items = items }
end

-- systems(state): SHIP SYSTEMS rows (20:2385) from GMCP Ship.Info and the flight state.
local function systems(state)
  state = state or {}
  local hud, rows = state.shipHud, {}
  for _, spec in ipairs({ { "hull", "HULL", "green" }, { "shield", "SHIELDS", "amber" }, { "energy", "FUEL", "amber" } }) do
    local gauge = gaugeById(hud, spec[1])
    local level = gauge and gauge.pct
    if level then rows[#rows + 1] = { label = spec[2], pct = level, text = level .. "%", color = spec[3] } end
  end
  local speed = speedOf(hud)
  if speed then rows[#rows + 1] = { label = "SPEED", pct = speed.pct, text = tostring(speed.value), color = "blue" } end
  local hyper = state.flight and state.flight.hyperReady
  return { rows = rows, hyper = hyper == true }
end

-- radar(position, contacts, targetName): RADAR 3D contacts relative to us,
-- nearest first: { name, category, dx, dy, dz, dist, target }.
local function radar(position, contacts, targetName)
  local out = {}
  if type(position) ~= "table" or type(contacts) ~= "table" then return out end
  local px, py, pz = tonumber(position.x) or 0, tonumber(position.y) or 0, tonumber(position.z) or 0
  local wanted = type(targetName) == "string" and targetName:lower() or nil
  local function blip(contact)
    local x, y, z = tonumber(contact.x), tonumber(contact.y), tonumber(contact.z)
    if not (x and y and z and type(contact.name) == "string") then return nil end
    local dx, dy, dz = x - px, y - py, z - pz
    return { name = contact.name, category = contact.category, dx = dx, dy = dy, dz = dz,
      dist = math.floor(math.sqrt(dx * dx + dy * dy + dz * dz) + 0.5),
      target = wanted ~= nil and contact.name:lower() == wanted }
  end
  for _, contact in ipairs(contacts) do
    local entry = blip(contact)
    if entry then out[#out + 1] = entry end
  end
  table.sort(out, function(a, b)
    if a.dist ~= b.dist then return a.dist < b.dist end
    return a.name < b.name
  end)
  return out
end

-- fire(weapon): the fire command for a weapon type ("fire <weapon type>").
local function fire(weapon)
  for _, known in ipairs(WEAPONS) do
    if known == weapon then return "fire " .. weapon end
  end
  return nil
end

-- split("Room | Area"): the room or place name and its area.
local function split(text)
  if type(text) ~= "string" then return nil, nil end
  local name, area = text:match("^(.-)%s*|%s*(.-)$")
  if not name then return text, nil end
  return name, area ~= "" and area or nil
end

-- room(snapshot): the room card (19:1887) and the exit rows (20:2721) from
-- the room panel snapshot (src/application/room-panel.lua).
local function room(snapshot)
  if type(snapshot) ~= "table" or type(snapshot.name) ~= "string" or snapshot.name == "" then return false end
  local name, area = split(snapshot.name)
  local where = {}
  if area then where[#where + 1] = area end
  if type(snapshot.planet) == "string" and snapshot.planet ~= "" then where[#where + 1] = snapshot.planet end
  local exits = {}
  local function row(exit)
    if not DIRECTIONS[exit.dir] then return nil end
    local to, toArea = split(exit.name)
    return { dir = exit.dir, label = DIRECTIONS[exit.dir], name = to or "", note = toArea or "" }
  end
  for _, exit in ipairs(snapshot.exits or {}) do
    local entry = row(exit)
    if entry then exits[#exits + 1] = entry end
  end
  return { name = name, area = table.concat(where, " · "):upper(), description = snapshot.description or {},
    entities = snapshot.entities or {}, exits = exits }
end

-- exit(dir, peek): the command an exit row sends: the direction (go) or
-- "scan <direction>" (PEEK); nil for anything that is not a direction.
local function exit(dir, peek)
  if not DIRECTIONS[dir] then return nil end
  return peek and ("scan " .. dir) or dir
end

-- places(map): PLACES ON THIS DECK (20:2625) from the holomap view: one row
-- per room name on this floor, the player's first, each with a room to walk to.
local function places(map)
  local out, byName = {}, {}
  if type(map) ~= "table" then return out end
  local function count(node)
    local name = split(node.name)
    if type(name) ~= "string" or name == "" then return end
    local place = byName[name]
    if not place then
      place = { name = name, vnum = node.num, rooms = 0, here = false }
      byName[name], out[#out + 1] = place, place
    end
    place.rooms = place.rooms + 1
    if node.num == map.current then place.here, place.vnum = true, node.num end
  end
  for _, node in ipairs(map.nodes or {}) do count(node) end
  table.sort(out, function(a, b)
    if a.here ~= b.here then return a.here end
    if a.rooms ~= b.rooms then return a.rooms > b.rooms end
    return a.name < b.name
  end)
  return out
end

-- channel(name): the RP LOG filter a chat message belongs to ("all" when unknown).
local function channel(name)
  for _, known in ipairs(CHANNELS) do
    if known == name then return name end
  end
  return "all"
end

-- tag(name): the short tag the RP LOG shows for a chat channel.
local function tag(name)
  return TAGS[name]
end

return {
  ACTIONS = ACTIONS, LOOK_KEYS = LOOK_KEYS, STATIONS = STATIONS, PILOT = PILOT, WEAPONS = WEAPONS,
  FILTERS = FILTERS, CHANNELS = CHANNELS, MODES = MODES,
  HELM = HELM, DIRECTIONS = DIRECTIONS,
  context = context, keys = keys, helmKeys = helmKeys, lookKeys = lookKeys, radarKeys = radarKeys, room = room, exit = exit, places = places, press = press, top = top, systems = systems, radar = radar, fire = fire,
  channel = channel, tag = tag,
}
