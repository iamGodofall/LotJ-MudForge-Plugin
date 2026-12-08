-- The fixed deck (base UI): what the player's screen shows right now. Pure.
-- Follows the accepted design "FIG-03 · Full screen 1440 (ground and helm)",
-- neutral theme; the local preview draws it (scripts/dev/build_preview.py):
--   ground (deck.html#ground): top status bar, left room card / exits / actions /
--     looking at, centre RP LOG, right holo map + places, bottom command bar
--     with the window dock;
--   helm (deck.html#helm): top ship bar, left station tabs / pilot keys / calculate /
--     ship systems / crew / autopilot config, centre RP LOG (same place),
--     right radar 3D + target and weapons, bottom command bar.
-- Only data the game gives is drawn: a panel without a source shows its
-- empty state, never invented values. Only keys usable right now are
-- listed: a key that cannot work in this context is left out, not dimmed.
-- Each value has one place: the top bar holds the character (vitals), the
-- SHIP SYSTEMS panel the ship (hull, shields, fuel, speed, hyperdrive).
--
-- Key colours follow the design's key caps: amber (act), blue (toggle/info),
-- green (clan/ok), red (weapons/danger), off (unlit).
-- A key with `prefill` puts "<command> " in the command bar for its
-- argument (the ▸ keys); a key with `command` sends it at once.

-- Every command is a LotJ help topic (docs/reference/lotj-commands.json).
-- UI-09 (UX review, docs/ui/ux-review-ui09.md): rare commands with no object
-- (`more = true`) sit in one MORE ▾ key's menu. FOLLOW is on the HERE rows'
-- menu and SCAN on each exit's PEEK, so neither is a key.
local ACTIONS = {
  { id = "search", label = "SEARCH", command = "search", color = "amber" },
  { id = "rest", label = "REST", command = "rest", color = "blue" },
  { id = "hail", label = "HAIL", command = "hail", color = "blue" },
  { id = "save", label = "SAVE", command = "save", color = "off", more = true },
  { id = "research", label = "RESEARCH ▸", prefill = "research", color = "amber", more = true },
  { id = "bank", label = "BANK", command = "bank list", color = "green", more = true },
  { id = "locker", label = "LOCKER", command = "locker list", color = "green", more = true },
  { id = "quit", label = "QUIT ▸", prefill = "quit", color = "red", more = true },
}
local MORE = { id = "more", label = "MORE ▾", color = "off" }

local LOOK_KEYS = {
  { id = "sayto", label = "SAYTO ▸", prefill = "sayto", color = "amber" },
  { id = "tell", label = "TELL ▸", prefill = "tell", color = "blue" },
  { id = "give", label = "GIVE ▸", prefill = "give", color = "amber" },
}

local STATIONS = {
  { id = "pilot", label = "PILOT" },
  { id = "nav", label = "NAV", open = "nav" },
  { id = "eng", label = "ENG", open = "systems" },
}

local PILOT = {
  { id = "launch", label = "LAUNCH ▸", hint = "orbit·hover·abort", prefill = "launch", color = "amber", needs = "pilotDocked" },
  { id = "land", label = "LAND ▸", hint = "pad · bay", prefill = "land", color = "amber", needs = "space" },
  { id = "course", label = "COURSE ▸", hint = "x y z · relative · AWAY", prefill = "course", color = "amber",
    needs = "piloting", wide = true },
  { id = "autopilot", label = "AUTOPILOT", command = "autopilot", color = "blue", needs = "piloting" },
  { id = "autotrack", label = "AUTOTRACK", command = "autotrack", color = "blue", needs = "piloting" },
  { id = "aconfig", label = "ACONFIG ▸", hint = "11 options", command = "aconfig", color = "amber", more = true },
}

-- Helm extras outside the pilot key grid: the CALCULATE box.
local HELM = {
  { id = "calculate", label = "CALCULATE ▸", prefill = "calculate", color = "amber", needs = "piloting" },
}

-- Radar row keys under the contacts.
local RADAR = {
  { id = "radar", label = "RADAR", command = "radar", color = "amber" },
  { id = "proximity", label = "PROX", command = "proximity", color = "amber" },
  { id = "chaff", label = "CHAFF", command = "chaff", color = "amber", needs = "space" },
}

local WEAPONS = { "laser", "missile", "torpedo" }
local DIRECTIONS = { north = "N", northeast = "NE", northwest = "NW", east = "E", west = "W", south = "S",
  southeast = "SE", southwest = "SW", up = "UP", down = "DOWN" }

-- RP LOG filter keys. `channel` is the chat-line channel a
-- key shows. Channels without a source yet (emote, ship) have no key.
local FILTERS = {
  { id = "all", label = "ALL", color = "amber" },
  { id = "local", label = "SAY", color = "amber" },
  { id = "tell", label = "TELL", color = "blue" },
  { id = "clan", label = "CLAN", color = "green" },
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
    position = state.position,
  }
end

-- DECK-26: REST/WAKE is one toggle. While resting or asleep it reads WAKE and is
-- lit (resting stands you up, asleep wakes you); otherwise REST. It keeps its
-- blue cap so the colour-sorted grid never moves (an amber STAND key used to jump).
local POSTURE = {
  resting = { label = "WAKE", command = "stand", posture = "wake" },
  sleeping = { label = "WAKE", command = "wake", posture = "wake" },
}
local function posed(key, now)
  if key.id ~= "rest" then return key end
  local swap = POSTURE[now.position]
  if not swap then return { id = key.id, label = key.label, command = key.command, color = key.color, active = false } end
  return { id = key.id, label = swap.label, command = swap.command, color = key.color, active = true, posture = swap.posture }
end

local function available(key, now)
  if key.needs == "piloting" then return now.piloting end
  if key.needs == "space" then return now.space end
  if key.needs == "pilotDocked" then return now.piloting and not now.space end
  return true
end

local function usable(key, now)
  return available(key, now) and (key.command ~= nil or key.prefill ~= nil)
end

-- keyList(list, now, allowed): the keys of a list usable now, in order; the
-- usable `more` keys go into one MORE ▾ key at the end (its `menu`).
-- allowed(id) is the action requirements check (src/domain/requirements.lua
-- over the known game state): a key it answers false for is left out; true
-- and "unknown" keep it.
local function keyList(list, now, allowed)
  local out, menu = {}, {}
  for _, listed in ipairs(list) do
    local key = posed(listed, now)
    local ok = usable(key, now) and (not allowed or allowed(key.id) ~= false)
    local item = ok and { id = key.id, label = key.label, hint = key.hint, color = key.color, wide = key.wide == true,
      active = key.active, posture = key.posture, tip = key.tip,
      does = key.command and { send = key.command } or key.prefill and { prefill = key.prefill } or nil }
    if item and listed.more then menu[#menu + 1] = item elseif item then out[#out + 1] = item end
  end
  if #menu > 0 then out[#out + 1] = { id = MORE.id, label = MORE.label, color = MORE.color, wide = false, menu = menu } end
  return out
end

-- keys(now): the left panel keys for this context.
local function keys(now, allowed)
  if now.place == "ship" then return keyList(PILOT, now, allowed) end
  return keyList(ACTIONS, now, allowed)
end

-- lookKeys(now): the LOOKING AT keys (a ▸ key puts its command in the bar).
local function lookKeys(now, allowed)
  return keyList(LOOK_KEYS, now, allowed)
end

-- radarKeys(now): RADAR · PROX · CHAFF under the contacts.
local function radarKeys(now, allowed)
  return keyList(RADAR, now, allowed)
end

-- helmKeys(now): the keys of the CALCULATE box.
local function helmKeys(now, allowed)
  return keyList(HELM, now, allowed)
end

local BY_ID = {}
for _, list in ipairs({ ACTIONS, LOOK_KEYS, PILOT, HELM, RADAR }) do
  for _, key in ipairs(list) do BY_ID[key.id] = key end
end

local function find(id)
  return BY_ID[id]
end

-- press(now, id, arg): what a key does now: { send = command } or
-- { prefill = "command " }; nil when it is unusable now or unknown. `arg` (a name
-- from the looking-at panel) completes a prefill.
local function press(now, id, arg, allowed)
  local key = find(id)
  if not key or not available(key, now) then return nil end
  key = posed(key, now)
  if allowed and allowed(id) == false then return nil end
  if key.command then return { send = key.command } end
  if not key.prefill then return nil end
  local text = key.prefill .. " "
  if type(arg) == "string" and arg:match("%S") then text = text .. arg .. " " end
  return { prefill = text }
end

local function speedOf(hud)
  local value, max = tostring(hud and hud.speed or ""):match("^Sp: (%-?%d+)/(%d+)")
  if not value then return nil end
  return { value = tonumber(value), max = tonumber(max) }
end

local function gaugeById(hud, id)
  for _, gauge in ipairs(hud and hud.gauges or {}) do
    if gauge.id == id then return gauge end
  end
  return nil
end

-- top(now, state): the 32 px status bar: the character only (HP, MV,
-- FORCE with bars) and, aboard, "AT HELM". Ship values are SHIP SYSTEMS'.
-- state: { vitals = vitals-hud view }
local function top(now, state)
  state = state or {}
  local items = {}
  local vitals = state.vitals or {}
  for _, spec in ipairs({ { "hp", "HP", "green" }, { "move", "MV", "amber" }, { "force", "FORCE", "blue" } }) do
    local gauge = vitals[spec[1]]
    local text = gauge and gauge.text ~= "" and gauge.text
    if text then items[#items + 1] = { id = spec[1], value = text, label = spec[2] .. " " .. text, pct = gauge.pct or 0, color = spec[3] } end
  end
  -- The game's bot flag (Char.Info.botting): no AFK protection while it is on.
  if state.botting then items[#items + 1] = { id = "botting", label = "BOTTING", light = true,
    tip = "The game's bot flag is on: only HELP BOTTING skills may run, and AFK does not protect you." } end
  -- What the prompt tells (src/domain/prompt-info.lua) and the comlink (GMCP Char.Chat).
  local prompt = state.prompt or {}
  if prompt.time then items[#items + 1] = { id = "time", value = prompt.time:upper(),
    label = (prompt.time == "night" and "☾ " or "☀ ") .. prompt.time:upper(), icon = prompt.time == "night" and "☾" or "☀",
    tip = "Time of day on this planet (HELP TIME)." } end
  if prompt.tone then items[#items + 1] = { id = "tone", value = prompt.tone:upper(), label = "TONE " .. prompt.tone:upper(),
    tip = "Your speaking tone on IC channels: TONE LIST shows the choices." } end
  if prompt.ambience then items[#items + 1] = { id = "ambience", value = prompt.ambience:upper(), label = "AMB " .. prompt.ambience:upper(),
    tip = "How loud this area is: how far yells and comlinks carry (HELP AMBIENCE)." } end
  if prompt.ooc then items[#items + 1] = { id = "ooc", value = prompt.ooc, label = "OOC " .. prompt.ooc,
    tip = "OOC points left: each OOC message spends one; they refill over time." } end
  -- HUD-05: the rest of the deck prompt (src/domain/prompt-info.lua DECK_PROMPT).
  if prompt.lang then items[#items + 1] = { id = "lang", value = prompt.lang:upper(), label = "LANG " .. prompt.lang:upper(),
    tip = "The language you speak: SPEAK <language> changes it (HELP LANGUAGES)." } end
  if prompt.carry then
    local value = prompt.carry .. "/" .. (prompt.maxCarry or "?")
    local max = tonumber(prompt.maxCarry) or 0
    items[#items + 1] = { id = "carry", value = value, label = "CARRY " .. value, color = "amber",
      pct = max > 0 and math.min(100, math.floor(prompt.carry * 100 / max + 0.5)) or 0,
      tip = "Weight you carry and the most you can carry; past it you cannot pick more up." }
  end
  local comm = state.comm
  if comm and comm.channel and comm.channel ~= "" then
    items[#items + 1] = { id = comm.encrypted and "commLocked" or "comm", value = comm.channel,
      label = "COMM " .. comm.channel .. (comm.encrypted and " 🔒" or ""),
      tip = "Your comlink frequency" .. (comm.encrypted and ", encrypted" or "") .. " (HELP COMMFREQ)." }
  elseif prompt.comm then
    items[#items + 1] = { id = "comm", value = prompt.comm, label = "COMM " .. prompt.comm,
      tip = "Your comlink frequency (HELP COMMFREQ)." }
  end
  if prompt.timer and prompt.timer > 0 then items[#items + 1] = { id = "timer", value = prompt.timer,
    label = "WAIT " .. prompt.timer, tip = "Action timer: you are busy with a skill and must wait before the next one." } end
  if prompt.mind then items[#items + 1] = { id = "mind", value = prompt.mind:upper(), label = "MIND " .. prompt.mind:upper(),
    tip = "Your mental state (SCORE: Mental status): drink, drugs and wounds change it." } end
  return { title = now.place == "ship" and "AT HELM" or nil, items = items }
end

-- systems(state): SHIP SYSTEMS from GMCP Ship.Info and the flight
-- state: segmented readouts for hull, shields and fuel, the speed for the
-- throttle ({ value, max } or nil) and the hyperdrive light.
local function systems(state)
  state = state or {}
  local hud, rows = state.shipHud, {}
  for _, spec in ipairs({ { "hull", "HULL", "green" }, { "shield", "SHIELDS", "amber" }, { "energy", "FUEL", "amber" } }) do
    local gauge = gaugeById(hud, spec[1])
    local level = gauge and gauge.pct
    if level then rows[#rows + 1] = { id = spec[1], label = spec[2], pct = level, text = level .. "%", color = spec[3] } end
  end
  local speed = speedOf(hud)
  local hyper = state.flight and state.flight.hyperReady
  return { rows = rows, speed = speed or false, hyper = hyper == true }
end

-- speed(value, max): the command the throttle sends ("speed <n>", clamped to
-- 0..max), or nil for anything that is not a number.
local function speed(value, max)
  value = tonumber(value)
  if not value then return nil end
  value = math.floor(math.max(0, math.min(tonumber(max) or value, value)) + 0.5)
  return "speed " .. value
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
  local name, area = text:match("^(.-)%s*|%s*(.-)%s*$")
  if not name then return text, nil end
  return name, area ~= "" and area or nil
end

-- ROOM-08: a person's name in HERE wears the game's own colours (the raw
-- line). Without them, a skin, fur or scale colour the row names ("a
-- blue-skinned Twi'lek", "with green skin", "grey-furred") tints it; LotJ
-- has no GMCP for it (skin colours are per race: HELP SHOWSKINCOLOR).
-- Tones are lifted for the dark console.
local SKIN = {
  blue = "#5AA9FF", green = "#6FD36F", red = "#FF6B5A", crimson = "#E0475B", pale = "#F1E3D3",
  fair = "#F5DCC4", tan = "#D9A66B", brown = "#B07A4A", dark = "#A0705A", black = "#8C8C8C",
  white = "#FFFFFF", grey = "#B5B9BE", gray = "#B5B9BE", silver = "#D0D6DC", purple = "#B58CFF",
  violet = "#B58CFF", lavender = "#C7A6FF", orange = "#FF9F43", yellow = "#F5D547", gold = "#E8C15A",
  golden = "#E8C15A", pink = "#FF8FC7", turquoise = "#3FE0D0", teal = "#2FC4B2", cyan = "#4FE0F0",
  olive = "#A8B060", ebony = "#7A6A60", bronze = "#CD8D4E", copper = "#C77B4A", rust = "#C1663B",
}
local SKIN_WORDS = { "(%a+)[%- ]skinned", "(%a+)[%- ]furred", "(%a+)[%- ]scaled", "(%a+) skin", "(%a+) fur", "(%a+) scales" }

-- tint(text): the colour of the skin, fur or scales the text names, or nil.
local function tint(text)
  if type(text) ~= "string" then return nil end
  local lower = text:lower()
  for _, pattern in ipairs(SKIN_WORDS) do
    local word = lower:match(pattern)
    if word and SKIN[word] then return SKIN[word] end
  end
  return nil
end

-- here(entities): the HERE rows: { text, tint }. Only a skin, fur or scale
-- colour the game's text names tints a row; a row's ANSI colour is not a skin
-- colour, so without a skin word it keeps the console's colour (the user, 2026-12-03).
local function here(entities)
  local rows = {}
  for i, text in ipairs(entities or {}) do rows[i] = { text = text, tint = tint(text) } end
  return rows
end

-- UI-09: a radar contact's menu. Each command names the contact (HELP TARGET,
-- FACE, COURSE "course AWAY <target>", HAIL "hail <ship> <message>"); FACE and
-- COURSE need the controls. COURSE flies to the contact: LotJ steers only to
-- coordinates (HELP VECTOR: "course (x) (y) (z)"), the ones the radar read for it.
-- The canopy's contact commands (src/domain/cockpit.lua) follow, answered by the cockpit.
-- JUMP (HELP HYPERSPACE: "calculate local (x) (y) (z)", the navcomputer refuses within
-- 500 units of anything) prefills a point JUMP_SHORT before the contact, to edit; LAND
-- prefills "land <name> " (HELP LAND: land <planet> <pad> | land <ship name> <hangar#>).
-- "flying" = at the controls in space.
local JUMP_SHORT = 600
local CONTACT = {
  { id = "target", label = "TARGET", send = "target", color = "red" },
  { id = "face", label = "FACE", send = "face", color = "amber", needs = "flying" },
  { id = "course", label = "COURSE", to = true, color = "amber", needs = "flying" },
  { id = "away", label = "COURSE AWAY", send = "course away", color = "amber", needs = "flying" },
  { id = "jump", label = "JUMP ▸", jump = true, color = "amber", needs = "flying" },
  { id = "land", label = "LAND ▸", prefill = "land", color = "amber", needs = "flying" },
  { id = "hail", label = "HAIL ▸", prefill = "hail", color = "blue" },
}
local function can(item, now)
  if item.needs == "flying" then return now.piloting == true and now.space == true end
  return not item.needs or now[item.needs]
end
local function whole(n) return string.format("%d", math.floor(n + 0.5)) end
local function contactMenu(now, extra)
  local out = {}
  for _, item in ipairs(CONTACT) do
    if can(item, now) then out[#out + 1] = { id = item.id, label = item.label, color = item.color } end
  end
  for _, item in ipairs(extra or {}) do out[#out + 1] = { id = item.id, label = item.label, color = "amber" } end
  return out
end
-- contact(now, id, name, at): { send } or { prefill } for one of CONTACT; nil for
-- another id (the canopy's), a command not usable now or a name that is not a ship's.
-- at: the contact's galactic { x, y, z } from the radar, for COURSE and JUMP; us: ours, for JUMP.
local function point(p)
  local x, y, z = tonumber(p and p.x), tonumber(p and p.y), tonumber(p and p.z)
  if x and y and z then return x, y, z end
end
local function contact(now, id, name, at, us)
  if type(name) ~= "string" or not name:match("^[%w][%w '%-]*$") then return nil end
  for _, item in ipairs(CONTACT) do
    if item.id == id and can(item, now) then
      local x, y, z = point(at)
      if item.to then
        if not x then return nil end
        return { send = "course " .. whole(x) .. " " .. whole(y) .. " " .. whole(z) }
      end
      if item.jump then
        local ux, uy, uz = point(us)
        if not (x and ux) then return nil end
        local dx, dy, dz = x - ux, y - uy, z - uz
        local d = math.sqrt(dx * dx + dy * dy + dz * dz)
        if d <= JUMP_SHORT then return nil end
        local k = (d - JUMP_SHORT) / d
        return { prefill = "calculate local " .. whole(ux + dx * k) .. " " .. whole(uy + dy * k) .. " " .. whole(uz + dz * k) .. " " }
      end
      if item.send then return { send = item.send .. " " .. name } end
      return { prefill = item.prefill .. " " .. name .. " " }
    end
  end
  return nil
end

-- room(snapshot): the room card and the exit rows from
-- the room panel snapshot (src/application/room-panel.lua).
local function room(snapshot)
  if type(snapshot) ~= "table" or type(snapshot.name) ~= "string" or snapshot.name == "" then return false end
  local name, area = split(snapshot.name)
  local where = {}
  if area then where[#where + 1] = area end
  -- A station that is its own planet (Ring of Kafrene) is named once.
  local planet = type(snapshot.planet) == "string" and snapshot.planet:match("^%s*(.-)%s*$") or nil
  if planet and planet ~= "" and (not area or planet:lower() ~= area:lower()) then
    where[#where + 1] = planet
  end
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
  -- actions: the HERE rows' menu (ROOM-02); effect: the last refused move (ROOM-04).
  return { name = name, area = table.concat(where, " · "):upper(), description = snapshot.description or {},
    entities = snapshot.entities or {}, here = here(snapshot.entities), exits = exits, actions = snapshot.actions or {},
    effect = type(snapshot.effect) == "table" and snapshot.effect or false,
    -- A room read from its text alone (no Room.Info, no vnum): the map has no data for it.
    mapless = snapshot.vnum == nil }
end

-- lookTarget(command): who or what "look <name>" (also l, examine, exa,
-- "look at <name>") looks at; nil for a plain look, a direction or
-- "look in <container>" (those answers stay in the RP LOG).
local LOOK_VERBS = { look = true, l = true, examine = true, exa = true }
local SHORT = { n = true, e = true, s = true, w = true, u = true, d = true, ne = true, nw = true, se = true, sw = true }
-- lookParts(lines): LOOKING AT in parts, as indexes into lines: desc (the
-- first paragraph), condition (the health line), worn ({ slot, item, index }
-- from "<slot> item" rows) and rest (anything else, after the description).
local CONDITIONS = { "perfect health", "condition%.$", "scratch", "bruise", "cuts", "wounds", "bleeding",
  "blood", "guts", "almost dead", "dying", "DYING" }
local function condition(text)
  if #text > 90 then return false end
  for _, word in ipairs(CONDITIONS) do if text:find(word) then return true end end
  return false
end
local function lookParts(lines)
  local out = { desc = {}, worn = {}, rest = {} }
  local done = false
  for index, line in ipairs(lines or {}) do
    local text = tostring(line):match("^%s*(.-)%s*$")
    local slot, item = text:match("^<([^>]+)>%s*(.+)$")
    if slot and item:gsub("&.", ""):lower() == "bare" then
      done = true -- an empty slot (DECK-11): not listed
    elseif slot then
      out.worn[#out.worn + 1] = { slot = slot, item = item, index = index }
      done = true
    elseif text == "" then
      done = done or #out.desc > 0
    elseif not out.condition and #out.desc > 0 and condition(text) then
      out.condition, done = index, true
    elseif text:match(" is using:$") or text:match(" is wearing:$") then
      done = true
    elseif not done then
      out.desc[#out.desc + 1] = index
    else
      out.rest[#out.rest + 1] = index
    end
  end
  return out
end

-- lookWho(name, parts, me): who LOOKING AT shows: "self" (self, me or your
-- own name), "person" (the answer has a health line or worn items), "thing",
-- or nil while no answer came. me: the character's name (GMCP Char.Info).
local function lookWho(name, parts, me)
  local word = tostring(name or ""):lower()
  if word == "self" or word == "me" or (type(me) == "string" and me ~= "" and word == me:lower()) then return "self" end
  if type(parts) ~= "table" or (#parts.desc == 0 and #parts.worn == 0 and not parts.condition) then return nil end
  return (parts.condition or #parts.worn > 0) and "person" or "thing"
end

local function lookTarget(command)
  if type(command) ~= "string" then return nil end
  local verb, rest = command:match("^%s*(%a+)%s+(.-)%s*$")
  if not verb or not LOOK_VERBS[verb:lower()] then return nil end
  rest = rest:gsub("^[Aa][Tt]%s+", "")
  local word = rest:lower()
  if rest == "" or word == "at" or word:match("^in%s") or DIRECTIONS[word] or SHORT[word] then return nil end
  return rest
end

-- exit(dir, peek): the command an exit row sends: the direction (go) or
-- "scan <direction>" (PEEK); nil for anything that is not a direction.
local function exit(dir, peek)
  if not DIRECTIONS[dir] then return nil end
  return peek and ("scan " .. dir) or dir
end

-- places(map): PLACES ON THIS DECK from the holomap view: one row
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

-- DECK-21 · whispers: partner(name) -> { id = "tell:<key>", key, name } for
-- one plain name (letters, ' and -), the person of a tell ("You → Arlo" is
-- Arlo); nil for anything else ("a tall Twi'lek").
local NAME = "^%a[%a'%-]*$"
local function partner(name)
  if type(name) ~= "string" then return nil end
  name = name:gsub("^%s*You → ", ""):match("^%s*(.-)%s*$")
  if not name:match(NAME) then return nil end
  local key = name:lower()
  return { id = "tell:" .. key, key = key, name = name }
end

-- channel(name): the RP LOG filter a chat message belongs to ("all" when
-- unknown); "tell:<key>" is the tab of the tells with one person.
local function channel(name)
  for _, known in ipairs(CHANNELS) do
    if known == name then return name end
  end
  local key = type(name) == "string" and name:match("^tell:(.+)$")
  if key and key:match(NAME) then return name end
  return "all"
end

-- tag(name): the short tag the RP LOG shows for a chat channel.
local function tag(name)
  return TAGS[name]
end

-- UI-01 · narrow deck: under NARROW px of width (a phone, a tablet in
-- portrait, a split screen) the three columns become one pane, chosen on a
-- tab bar at the bottom (the phone screens, scripts/ui/cards/mobile_se.py).
-- A pane names a column, so the choice holds on the ground and aboard.
-- NARROW is MudForge's own phone switch: v2.0.6923 shows its phone layout
-- (top session bar, bottom Look/Inv/Who/Score row and input) below
-- innerWidth 768; 768 is desktop (measured live 2026-12-04,
-- docs/mudforge-questions.md 2.6). The deck's container query and the pads'
-- full-width rule take this number (src/adapters/ui/lotj-deck.lua @NARROW@).
local NARROW, PANE = 768, "center"
local PANES = {
  ground = { { id = "left", label = "ROOM" }, { id = "center", label = "RP LOG" }, { id = "right", label = "MAP" } },
  ship = { { id = "left", label = "HELM" }, { id = "center", label = "RP LOG" }, { id = "right", label = "RADAR" } },
}
local PANE_IDS = { left = 1, center = 2, right = 3 }

-- pane(id): the pane id, or nil for anything that is not one.
local function pane(id)
  return PANE_IDS[id] and id or nil
end

-- panes(now, active): the tab bar for this place, the chosen pane lit (the RP LOG when unknown).
local function panes(now, active)
  active = pane(active) or PANE
  local out = {}
  for i, tab in ipairs(PANES[now.place] or PANES.ground) do
    out[i] = { id = tab.id, label = tab.label, active = tab.id == active }
  end
  return out
end

-- step(id, n): the pane n tabs on, round the bar.
local function step(id, n)
  local order = PANES.ground
  local at = PANE_IDS[pane(id) or PANE]
  return order[(at - 1 + n) % #order + 1].id
end

-- UI-01 · phone fit: MudForge's top and bottom bars take part of getWindowSize()
-- and no call reports the area left for widgets (docs/mudforge-questions.md 2.6).
-- Measured live: a wide window leaves INSET px to them; MudForge's phone layout
-- (below NARROW: 375 x 812, 700 x 800, 748 x 986) shows widgets from 58 px down
-- to 160 px above the bottom edge. The player tunes either one with lotj-layout inset <px>.
local INSET, PHONE_INSET = 92, 160

-- insetKey(width): the saved setting for this window, phone or desktop.
local function insetKey(width)
  return width < NARROW and "phoneInset" or "inset"
end

-- inset(width, saved): the px the deck leaves above the window's bottom edge.
local function inset(width, saved)
  local key = insetKey(width)
  return tonumber((saved or {})[key]) or (key == "inset" and INSET or PHONE_INSET)
end

-- padPlace(window, size, inset): where a pad the dock opens (the Comms Hub)
-- first shows: inside the window, under the top bar (PAD_TOP) and above the
-- command bar with the dock keys (PAD_BOTTOM over the inset), at the right,
-- so it never covers its own key; it shrinks to fit, down to 120 px tall.
local PAD_TOP, PAD_BOTTOM, PAD_MARGIN = 44, 72, 8
local function padPlace(window, size, inset)
  local width = math.max(160, math.min(size.width, window.width - 2 * PAD_MARGIN))
  local room = window.height - (tonumber(inset) or 0) - PAD_BOTTOM - PAD_TOP
  local height = math.max(120, math.min(size.height, room))
  return { x = math.max(PAD_MARGIN, window.width - width - 2 * PAD_MARGIN), y = PAD_TOP, width = width, height = height }
end

-- UI-17 · startPlaces(window): where MudForge's own widgets (status bar, Comms Hub,
-- ship HUD, radar, Datapad) first show, from getWindowSize() like the deck's fit.
-- A wide window keeps the desktop places (a 60/40 split, the status bar 96 px over
-- the bottom edge); a smaller one keeps every widget inside it, PAD_MARGIN from the
-- right edge, and a phone's status bar above its bigger bottom bars (PHONE_INSET).
local START_SIZES = {
  statusBar = { width = 320, height = 64 }, commsHub = { width = 360, height = 420 },
  shipHud = { width = 320, height = 220 }, radar = { width = 180, height = 180 }, datapad = { width = 600, height = 470 },
}
local function startPlaces(window)
  local width, height = tonumber(window and window.width) or 0, tonumber(window and window.height) or 0
  local function place(name, x, y)
    local size = START_SIZES[name]
    return {
      x = math.max(0, math.min(x, width - size.width - PAD_MARGIN)),
      y = math.max(0, math.min(y, height - size.height)),
    }
  end
  local right = math.floor(width * 0.60) + 20
  local barY = width < NARROW and height - PHONE_INSET - START_SIZES.statusBar.height or height - 96
  return {
    statusBar = place("statusBar", 20, barY),
    commsHub = place("commsHub", right, math.floor(height * 0.50)),
    shipHud = place("shipHud", right, 20),
    radar = place("radar", right, 20),
    datapad = place("datapad", 20, 60),
  }
end

-- Plugin shortcuts (addMacro and the command palette): MudForge gives the
-- keyboard back to its own prompt, so the deck's keys can't count on the
-- page having focus (docs/mudforge-feedback.md 4.6). Alt+Shift keys only:
-- MudForge binds F keys, the numpad or Ctrl/Alt/Cmd combos, Alt+1..0 are the
-- chat tabs and Alt+Shift+D is its Disconnect.
local SHORTCUTS = {
  { id = "prev", key = "Alt+Shift+Left", action = "pane", arg = -1, title = "LOTJ deck · previous panel" },
  { id = "next", key = "Alt+Shift+Right", action = "pane", arg = 1, title = "LOTJ deck · next panel" },
  { id = "left", key = "Alt+Shift+R", action = "pane", arg = "left", title = "LOTJ deck · ROOM / HELM panel" },
  { id = "center", key = "Alt+Shift+L", action = "pane", arg = "center", title = "LOTJ deck · RP LOG panel" },
  { id = "right", key = "Alt+Shift+M", action = "pane", arg = "right", title = "LOTJ deck · MAP / RADAR panel" },
  { id = "theme", key = "Alt+Shift+T", action = "theme", title = "LOTJ deck · THEME menu" },
  { id = "keys", key = "Alt+Shift+K", action = "keys", title = "LOTJ deck · keyboard to the deck keys" },
}

return {
  SKIN = SKIN, tint = tint, CONTACT = CONTACT, contactMenu = contactMenu, contact = contact,
  ACTIONS = ACTIONS, LOOK_KEYS = LOOK_KEYS, STATIONS = STATIONS, PILOT = PILOT, WEAPONS = WEAPONS,
  FILTERS = FILTERS, CHANNELS = CHANNELS, MODES = MODES,
  HELM = HELM, DIRECTIONS = DIRECTIONS, RADAR = RADAR, TAGS = TAGS, PANES = PANES, POSTURE = POSTURE,
  context = context, keys = keys, lookTarget = lookTarget, lookParts = lookParts, lookWho = lookWho, speed = speed, helmKeys = helmKeys, lookKeys = lookKeys, radarKeys = radarKeys, room = room, exit = exit, places = places, press = press, top = top, systems = systems, radar = radar, fire = fire,
  channel = channel, tag = tag, partner = partner,
  NARROW = NARROW, PANE = PANE, SHORTCUTS = SHORTCUTS, pane = pane, panes = panes, step = step,
  INSET = INSET, PHONE_INSET = PHONE_INSET, inset = inset, insetKey = insetKey,
  PAD_TOP = PAD_TOP, PAD_BOTTOM = PAD_BOTTOM, padPlace = padPlace,
  START_SIZES = START_SIZES, startPlaces = startPlaces,
}
