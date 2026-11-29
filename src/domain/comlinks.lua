-- Comlinks (COMMS-02): which channel and encryption code each comlink is on.
-- Pure: no host calls. Line shapes and the `comlinks` command follow upstream
-- lotj-mudlet-ui src/triggers/comlink-info and src/scripts/comlink-info.
-- A store is { [comlink name] = { channel = n, encryption = n, note = text? } }.

local USAGE = {
  "uso: comlinks [list] · comlinks notes · comlinks note <comlink> [\"nota\"] · comlinks delete <comlink> · comlinks reset",
}

local function trim(text)
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Upstream cleanupComlinkName: drop "(Humming)", "(2)" counts and quotes.
local function cleanName(text)
  text = trim(text:gsub("%(Humming%)", ""):gsub("%(%d+%)", ""))
  return (text:gsub("[\"']", ""))
end

local function number(text)
  return tonumber(trim(text)) or 0
end

local function seen(name, channel, encryption)
  name = cleanName(name)
  if name == "" then return nil end
  return { name = name, channel = channel and number(channel), encryption = encryption and number(encryption) }
end

-- read(line): { name, channel?, encryption? } for a line that names a comlink's setting, else nil.
local function read(line)
  if type(line) ~= "string" then return nil end
  local name, value = line:match("^You tune (.*) to channel (.*)%.$")
  if name then return seen(name, value) end
  name, value = line:match("^You set (.*) to encryption code (.*)%.$")
  if name then return seen(name, nil, value) end
  local channel, encryption
  name, channel, encryption = line:gsub("^Current comlink now:", ""):match("^(.*) Frequency:(.*) Encryption:(.*)$")
  if name then return seen(name, channel, encryption) end
  local rest
  name, channel, rest = line:match("^<[^>]*> +(.-) %(Channel: ([^)]*)%)(.*)$")
  if not name then return nil end
  return seen(name, channel, rest:match("^ %(Code: ([^)]*)%)$"))
end

local function copy(store)
  local result = {}
  for name, item in pairs(store or {}) do
    result[name] = { channel = item.channel, encryption = item.encryption, note = item.note }
  end
  return result
end

-- register(store, seen): a new store with the comlink's setting, or nil when nothing changed.
local function register(store, item)
  local old = (store or {})[item.name]
  local channel = item.channel or (old and old.channel) or 0
  local encryption = item.encryption or (old and old.encryption) or 0
  if old and old.channel == channel and old.encryption == encryption then return nil end
  local result = copy(store)
  result[item.name] = { channel = channel, encryption = encryption, note = old and old.note }
  return result
end

-- list(store): rows sorted by name (ignoring case), for the Comms Hub.
local function list(store)
  local rows = {}
  for name, item in pairs(store or {}) do
    rows[#rows + 1] = { name = name, channel = item.channel, encryption = item.encryption, note = item.note }
  end
  table.sort(rows, function(a, b) return a.name:lower() < b.name:lower() end)
  return rows
end

-- load(saved): the saved store with old or broken entries cleaned.
local function load(saved)
  local store = {}
  if type(saved) ~= "table" then return store end
  for name, item in pairs(saved) do
    if type(name) == "string" and type(item) == "table" then
      local note = type(item.note) == "string" and item.note ~= "" and item.note or nil
      store[name] = { channel = tonumber(item.channel) or 0, encryption = tonumber(item.encryption) or 0, note = note }
    end
  end
  return store
end

local function describe(row)
  local text = ("%s · canal %d · código %d"):format(row.name, row.channel, row.encryption)
  if row.note then text = text .. " · nota: " .. row.note end
  return text
end

-- First comlink (by name order) whose name or note contains the keyword, as upstream.
local function find(store, keyword)
  keyword = keyword:lower()
  for _, row in ipairs(list(store)) do
    if row.name:lower():find(keyword, 1, true) or (row.note and row.note:lower():find(keyword, 1, true)) then
      return row.name
    end
  end
end

-- `"two words" rest` or `word rest`.
local function split(text)
  local first, rest = text:match('^"([^"]*)"%s*(.*)$')
  if not first then first, rest = text:match("^(%S+)%s*(.*)$") end
  return first, rest
end

local function unquote(text)
  return text:match('^"(.*)"$') or text
end

-- command(store, args): new store (or nil when unchanged) and lines to print.
local function command(store, args)
  args = trim(tostring(args or ""))
  local verb, rest = args:match("^(%S*)%s*(.*)$")
  verb = verb:lower()
  if verb == "" or verb == "list" or verb == "notes" then
    local lines = {}
    for _, row in ipairs(list(store)) do
      if verb ~= "notes" or row.note then lines[#lines + 1] = describe(row) end
    end
    if #lines == 0 then lines[1] = verb == "notes" and "nenhum comlink com nota" or "nenhum comlink guardado" end
    return nil, lines
  elseif verb == "reset" then
    return {}, { "comlinks apagados" }
  elseif verb == "delete" and rest ~= "" then
    local keyword = unquote(rest)
    local name = find(store, keyword)
    if not name then return nil, { "comlink não encontrado: " .. keyword } end
    local result = copy(store)
    result[name] = nil
    return result, { "comlink removido: " .. name }
  elseif verb == "note" and rest ~= "" then
    local keyword, note = split(rest)
    local name = find(store, keyword)
    if not name then return nil, { "comlink não encontrado: " .. keyword } end
    note = unquote(note)
    local result = copy(store)
    if note == "" then
      result[name].note = nil
      return result, { "nota removida de " .. name }
    end
    result[name].note = note
    return result, { "nota em " .. name .. ": " .. note }
  end
  return nil, USAGE
end

return { read = read, register = register, list = list, load = load, command = command, USAGE = USAGE }
