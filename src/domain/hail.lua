-- HAIL destinations (ROOM-06): the answer to a bare `hail` as places to
-- click. Pure. LotJ's HELP HAIL lists them as "NAME - what it is for"
-- (tests/fixtures/hail); a comma list or columns are read too, so the
-- screen still works if the live layout differs. A sentence (a refusal,
-- the cost) is kept as a note; a header ending in ":" is dropped.
local MAX_NAME = 32

local function trim(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end

-- titled("CORONET HOSPITAL") -> "Coronet Hospital"; mixed case is kept.
local function titled(name)
  if name:upper() ~= name then return name end
  return (name:lower():gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end

local function placeName(text)
  local name = trim(text)
  if name == "" or #name > MAX_NAME or not name:match("^%a[%a%d '%-]*$") then return nil end
  return titled(name)
end

-- boxed(line): a row of the live boxed list (2026-12-03): "[*] Place [*]",
-- its "[*] Available Destinations [*]" header or a "[----]" rule.
local function boxed(line)
  return type(line) == "string" and (line:match("^%s*%[%*%].*%[%*%]%s*$") ~= nil or line:match("^%s*%[%-+%]%s*$") ~= nil)
end

-- parse(lines, isPrompt) -> { places = { { name, go, note } }, notes = { text } }
local function parse(lines, isPrompt)
  local places, notes, seen = {}, {}, {}
  local function add(text, note)
    local name = placeName(text)
    if not name or seen[name:lower()] then return name ~= nil end
    seen[name:lower()] = true
    places[#places + 1] = { name = name, go = name:lower(), note = note }
    return true
  end
  local function read(line)
    if line == "" or (isPrompt and isPrompt(line)) or line:match(":$") then return end
    if boxed(line) then
      local name = line:match("^%[%*%]%s*(.-)%s*%[%*%]$")
      if name and name:lower() ~= "available destinations" then add(name) end
      return
    end
    local name, note = line:match("^(.-)%s*%-%s+(.+)$")
    if name and placeName(name) then add(name, trim(note)); return end
    if line:find(",", 1, true) and not line:match("[.!?]$") then
      for part in line:gmatch("[^,]+") do add(part) end
      return
    end
    if line:find("%S%s%s+%S") then
      for part in (line .. "  "):gmatch("(.-)%s%s+") do add(part) end
      return
    end
    if line:match("[.!?]$") or not add(line) then notes[#notes + 1] = line end
  end
  for _, raw in ipairs(type(lines) == "table" and lines or {}) do read(type(raw) == "string" and trim(raw) or "") end
  return { places = places, notes = notes }
end

-- isList(command): a bare `hail` (the list), not `hail <place>`.
local function isList(command)
  return type(command) == "string" and command:lower():match("^%s*hail%s*$") ~= nil
end

-- command(place): what clicking a place sends.
local function command(place)
  if type(place) ~= "table" or type(place.go) ~= "string" or place.go == "" then return nil end
  return "hail " .. place.go
end

return { parse = parse, isList = isList, command = command, boxed = boxed }
