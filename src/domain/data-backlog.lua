-- Data backlog rules (DATA-02): items and ship models the player saw that
-- the plugin's data does not know yet, kept only with the player's consent.
-- Pure: no host calls. An entry keeps a kind, a name, keywords, where it was
-- seen (source, room number, planet) and nothing else. Private text (emails,
-- passwords, tells, links, long numbers, quoted speech) is never kept, and is
-- checked again before a link is made. The player sends the list by opening a
-- pre-filled issue on the plugin's public GitHub repository and submitting it
-- by hand (docs/data-request/schema.md).

local LIMIT, TEXT_MAX, URL_MAX = 200, 80, 6000
local ISSUES = "https://github.com/maxjonata/LotJ-MudForge-Plugin/issues/new"

-- Lower-case patterns of text that may be private.
local PRIVATE = { "@", "password", "passwd", "e%-?mail", "tells? you", "you tell", "://", "%d%d%d%d%d%d", '"' }

local function clean(text)
  if type(text) ~= "string" then return nil end
  text = text:gsub("&.", ""):gsub("%c", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  return text
end

local function private(text)
  if type(text) ~= "string" then return false end
  local lower = text:lower()
  for _, pattern in ipairs(PRIVATE) do
    if lower:find(pattern) then return true end
  end
  return false
end

-- usable(text): the cleaned text, or nil when empty, too long or private.
local function usable(text)
  text = clean(text)
  if not text or text == "" or #text > TEXT_MAX or private(text) then return nil end
  return text
end

-- where(roomInfo): { room, planet } from a Room.Info packet; never room text.
local function where(packet)
  if type(packet) ~= "table" then return {} end
  return { room = tonumber(packet.vnum), planet = usable(packet.planet) }
end

local function entry(kind, name, keys, source, seen)
  return { kind = kind, name = name, keys = keys, source = source, room = seen.room, planet = seen.planet }
end

-- item({ name, key }, source, where): an item entry, or nil.
local function item(found, source, seen)
  if type(found) ~= "table" or type(found.name) ~= "string" then return nil end
  local name = usable((found.name:gsub("%s*%b()%s*$", "")))
  if not name then return nil end
  return entry("item", name, usable(found.key), source, seen or {})
end

local function number(text) return tonumber(text) ~= nil end

-- shipModel(radarRow): "Light Freighter" from "Light Freighter 'Red Fury' 10 -20 30".
-- The ship's own name (in quotes) is the owner's choice and is never kept.
local function shipModel(line)
  if type(line) ~= "string" then return nil end
  local model, x, y, z = line:match("^%s*(.-)%s+'.*'%s+(%S+)%s+(%S+)%s+(%S+)%s*$")
  if not model or not (number(x) and number(y) and number(z)) or not model:match("%a") then return nil end
  return usable(model)
end

local function ship(model, source, seen)
  model = usable(model)
  return model and entry("ship", model, nil, source, seen or {}) or nil
end

local function id(found) return found.kind .. "|" .. found.name:lower() end

-- add(list, entry, known?) -> true when the entry joined the list.
-- known(kind, name) -> true when the plugin's data already has it.
local function add(list, found, known)
  if not found or #list >= LIMIT or (known and known(found.kind, found.name)) then return false end
  local key = id(found)
  for _, other in ipairs(list) do
    if id(other) == key then return false end
  end
  list[#list + 1] = found
  return true
end

local function line(found)
  local seen = { found.source }
  if found.room then seen[#seen + 1] = "room " .. found.room end
  if found.planet then seen[#seen + 1] = found.planet end
  local keys = found.keys and (" | keys: " .. found.keys) or ""
  return ("- %s | %s%s | seen: %s"):format(found.kind, found.name, keys, table.concat(seen, ", "))
end

local function encode(text)
  return (text:gsub("[^%w%-_%.~]", function(char) return ("%%%02X"):format(char:byte()) end))
end

local HEADER = "Things the LOTJ Companion plugin saw in Legends of the Jedi and could not find in its data.\n"
  .. "Reported by a player who opted in. No player names, tells, room text or account data.\n\n"

-- issueLinks(list, version) -> { { label, url } }: one pre-filled issue per part,
-- each URL at most URL_MAX long. Private entries are dropped here again.
local function issueLinks(list, version)
  local lines = {}
  for _, found in ipairs(list) do
    if usable(found.name) and (found.keys == nil or usable(found.keys)) then lines[#lines + 1] = line(found) end
  end
  if #lines == 0 then return {} end
  local footer = "\n\nLOTJ Companion " .. tostring(version)
  local parts, current = {}, {}
  -- Room for the title, the encoded header and footer: about 600 characters.
  local budget = URL_MAX - #ISSUES - 600
  local size = 0
  for _, text in ipairs(lines) do
    local cost = #encode(text .. "\n")
    if size + cost > budget and #current > 0 then
      parts[#parts + 1], current, size = current, {}, 0
    end
    current[#current + 1], size = text, size + cost
  end
  parts[#parts + 1] = current
  local links = {}
  for index, part in ipairs(parts) do
    local title = ("[data report] %d unknown %s"):format(#lines, #lines == 1 and "thing" or "things")
    if #parts > 1 then title = title .. (" (part %d/%d)"):format(index, #parts) end
    local body = HEADER .. table.concat(part, "\n") .. footer
    links[#links + 1] = { label = title, url = ISSUES .. "?title=" .. encode(title) .. "&body=" .. encode(body) }
  end
  return links
end

local MESSAGES = {
  en = {
    on = "reports on: items and ship models the plugin does not know are noted here. lotj-data send makes the link, lotj-data off stops.",
    off = "reports off: nothing is noted and the list was cleared. lotj-data on turns them on again.",
    status = "reports %s · %d noted · lotj-data on | off | list | send | clear",
    empty = "nothing noted yet.",
    send = "click to open a pre-filled GitHub issue, read it, then press Submit (a GitHub account is needed). Then lotj-data clear.",
    consent = "reports are off: lotj-data on first.",
    cleared = "the list was cleared.",
    unknown = "unknown option: lotj-data on | off | list | send | clear",
  },
  ["pt-BR"] = {
    on = "relatos ligados: itens e modelos de nave que o plugin não conhece ficam anotados aqui. lotj-data send gera o link, lotj-data off desliga.",
    off = "relatos desligados: nada é anotado e a lista foi apagada. lotj-data on liga de novo.",
    status = "relatos %s · %d anotados · lotj-data on | off | list | send | clear",
    empty = "nada anotado ainda.",
    send = "clique para abrir uma issue do GitHub já preenchida, leia e aperte Submit (precisa de uma conta no GitHub). Depois, lotj-data clear.",
    consent = "os relatos estão desligados: primeiro lotj-data on.",
    cleared = "a lista foi apagada.",
    unknown = "opção desconhecida: lotj-data on | off | list | send | clear",
  },
}

local function message(lang, key)
  return (MESSAGES[lang] or MESSAGES.en)[key]
end

local PROMPTS = {
  ["pt-BR"] = {
    text = "Ajude a desenhar o jogo: o LOTJ pode anotar itens e modelos de nave que ainda não conhece (nome, palavras-chave, número da sala). "
      .. "Nada é enviado sozinho: você revisa e envia por um link do GitHub. Nunca anota nomes de jogadores, tells, descrições de sala nem o e-mail da conta.",
    yes = "[SIM]", no = "[NÃO]",
  },
  en = {
    text = "Help draw the game: LOTJ can note items and ship models it does not know yet (name, keywords, room number). "
      .. "Nothing is sent by itself: you review it and send it through a GitHub link. It never notes player names, tells, room descriptions or the account email.",
    yes = "[YES]", no = "[NO]",
  },
}

-- prompt(lang): the consent question in the interface language (English for any other).
local function prompt(lang)
  local words = PROMPTS[lang] or PROMPTS.en
  return {
    lines = { words.text },
    yes = { label = words.yes, action = "lotj-data yes" },
    no = { label = words.no, action = "lotj-data no" },
    later = "lotj-data on | off · lotj-set data_reports",
  }
end

return {
  LIMIT = LIMIT, URL_MAX = URL_MAX, ISSUES = ISSUES, MESSAGES = MESSAGES,
  private = private, where = where, item = item, shipModel = shipModel, ship = ship,
  add = add, line = line, issueLinks = issueLinks, message = message, prompt = prompt,
}
