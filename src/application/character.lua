-- CHARACTER panel use case: inventory, equipment, stats (`score`) and who,
-- each a tab a new player can read and act on without typing.
-- A tab refreshes by sending its command; the lines up to the prompt are
-- that answer: parsed for the panel and kept off the RP LOG.
-- Item keys: LOOK / WEAR / REMOVE send at once; DROP prefills the command
-- bar, so nothing is lost by a stray click. WHO names: LOOK sends, TELL
-- opens a whisper to the name (the deck's TELL <NAME> mode) or, without
-- one, prefills "tell <name> " for the message.
-- ports: rules (src/adapters/text/character-output.lua), send(command) -> bool,
-- prefill(text), whisper(name) -> bool (optional), publish(view), isPrompt(line) -> bool,
-- schedule(ms, fn) -> cancel function or nil; t(key, vars, default) (I18N-02,
-- optional): tab labels by key (char.tab.<id>), the English here as default;
-- kinds (UI-10, optional: src/domain/item-kind.lua): each item gets its kind
-- and colour group, each attribute its icon and group, and the view an icons
-- table { field = { icon, group } } for the stats tab's fixed fields.

local TABS = {
  -- The inventory tab also lists what you wear: equipment is read right after it.
  { id = "inventory", label = "INVENTORY", command = "inventory", parse = "inventory", also = "equipment" },
  { id = "equipment", label = "EQUIPMENT", command = "equipment", parse = "equipment" },
  { id = "stats", label = "STATS", command = "score", parse = "score" },
  { id = "who", label = "WHO", command = "who", parse = "who" },
}
local MAX_LINES, WINDOW_MS = 80, 2500
local FIELDS = { "name", "race", "align", "hp", "mv", "credits", "bank", "weight", "status", "mind", "speaking" }
local SENDS = { look = "look", wear = "wear", remove = "remove" }
local PREFILLS = { drop = "drop", tell = "tell" }

local function tab(id)
  for _, entry in ipairs(TABS) do if entry.id == id then return entry end end
  return nil
end

local function new(ports)
  local open, current, loading = false, "inventory", nil
  local data, capture = {}, nil
  local api = {}

  local icons = nil
  if ports.kinds then
    icons = {}
    for _, field in ipairs(FIELDS) do icons[field] = { ports.kinds.stat(field) } end
  end

  -- mark(id, parsed): with the kinds port, icons and colour groups on the rows.
  local function mark(id, parsed)
    local kinds = ports.kinds
    if not kinds or type(parsed) ~= "table" then return parsed end
    if id == "inventory" or id == "equipment" then
      for _, item in ipairs(parsed) do
        item.kind = kinds.kind(item.name, item.slot)
        item.group = kinds.group(item.kind)
      end
    elseif id == "stats" then
      for _, entry in ipairs(parsed.stats or {}) do entry.icon, entry.group = kinds.stat(entry.name) end
    end
    return parsed
  end

  local function view()
    local tabs = {}
    for _, entry in ipairs(TABS) do
      local key = "char.tab." .. entry.id
      tabs[#tabs + 1] = { id = entry.id, label = ports.t and ports.t(key, nil, entry.label) or entry.label }
    end
    return { open = open, tab = current, tabs = tabs, loading = loading or false,
      inventory = data.inventory or false, equipment = data.equipment or false,
      stats = data.stats or false, who = data.who or false, icons = icons }
  end
  local function publish() ports.publish(view()) end

  local function finish()
    local done = capture
    if not done then return end
    capture = nil
    if done.cancel then done.cancel() end
    data[done.tab.id] = mark(done.tab.id, ports.rules[done.tab.parse](done.lines))
    loading = nil
    if done.tab.also and api.refresh(done.tab.also) then return end
    publish()
  end

  -- refresh(id): send the tab's command and read its answer.
  function api.refresh(id)
    local entry = tab(id or current)
    if not entry or not ports.send(entry.command) then return false end
    capture = { tab = entry, lines = {} }
    loading = entry.id
    capture.cancel = ports.schedule and ports.schedule(WINDOW_MS, finish) or nil
    publish()
    return true
  end

  -- open(id): show the panel on a tab (inventory by default) and refresh it.
  function api.open(id)
    open, current = true, tab(id) and id or current
    publish()
    return api.refresh(current)
  end
  function api.close() open = false; publish() end

  -- select(id): another tab; refreshed the first time it is shown.
  function api.select(id)
    if not tab(id) then return false end
    current = id
    if not data[id] then return api.refresh(id) end
    publish()
    return true
  end

  -- act(kind, key): an item key. Wearing or removing changes both lists.
  function api.act(kind, key)
    if type(key) ~= "string" or key == "" then return false end
    if kind == "tell" and ports.whisper then return ports.whisper(key) == true end
    if PREFILLS[kind] then ports.prefill(PREFILLS[kind] .. " " .. key .. " "); return true end
    local verb = SENDS[kind]
    if not verb or not ports.send(verb .. " " .. key) then return false end
    if verb ~= "look" then data.inventory, data.equipment = nil, nil end
    return true
  end

  -- line(text) -> true when the line belongs to a tab's answer (keep it off the RP LOG).
  function api.line(text)
    if not capture or type(text) ~= "string" then return false end
    if ports.isPrompt and ports.isPrompt(text) then finish(); return true end
    local lines = capture.lines
    lines[#lines + 1] = text
    if #lines >= MAX_LINES then finish() end
    return true
  end

  api.view = view
  return api
end

return { new = new, TABS = TABS }
