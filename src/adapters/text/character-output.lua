-- Character output (CHARACTER panel): the answers of `inventory`,
-- `equipment`, `score` and `who` as plain tables. Layouts recorded live on
-- LotJ (2026-12-02, tests/fixtures/character). Pure.
-- Each parser takes the answer's lines (clean text) and never fails: a line
-- it does not know is skipped.

local function trim(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end

-- keyword(name): the word the game takes for an item: the last word of its
-- name without a trailing "(condition)" ("A pair of combat gloves (superb)"
-- -> "gloves").
local function keyword(name)
  local bare = trim((name:gsub("%s*%b()%s*$", "")))
  local word = bare:match("([%w'-]+)[^%w'-]*$")
  return word and word:lower() or bare:lower()
end

-- inventory(lines) -> { { name, key, count } }
local function inventory(lines)
  local items, open = {}, false
  for _, line in ipairs(lines or {}) do
    if line:match("^You are carrying:") then open = true
    elseif open and line:match("^%s+%S") then
      local text = trim(line)
      local count, name = text:match("^%((%d+)%)%s*(.+)$")
      name = name or text
      if not name:match("^Nothing%.?$") then items[#items + 1] = { name = name, key = keyword(name), count = tonumber(count) or 1 } end
    end
  end
  return items
end

-- equipment(lines) -> { { slot, name, condition, key } }
local function equipment(lines)
  local worn = {}
  for _, line in ipairs(lines or {}) do
    local slot, rest = line:match("^<([^>]+)>%s*(.-)%s*$")
    if slot and rest ~= "" then
      local name, condition = rest:match("^(.-)%s*%(([^)]*)%)$")
      name = name or rest
      worn[#worn + 1] = { slot = slot, name = name, condition = condition or "", key = keyword(name) }
    end
  end
  return worn
end

local STATS = { "Str", "Dex", "Con", "Int", "Wis", "Cha", "Lck", "Frc" }

-- score(lines) -> { name, race, align, hp, maxHp, move, maxMove, stats = { { name, value } },
--   classes = { { name, level, max } }, credits, bank, weight, maxWeight, position, mental, speaking }
-- The email line is never read.
local function score(lines)
  local out = { stats = {}, classes = {} }
  local stats = {}
  for _, line in ipairs(lines or {}) do
    if not line:find("email", 1, true) then
      out.name = out.name or line:match("^%s*Score for (.-)%s*$")
      out.race = out.race or line:match("^Race:%s*(%S+)")
      out.align = out.align or line:match("Align:%s*(%a+)")
      local hp, maxHp = line:match("Hit Points:%s*(%d+) of (%d+)")
      if hp then out.hp, out.maxHp = tonumber(hp), tonumber(maxHp) end
      local mv, maxMv = line:match("Move:%s*(%d+) of (%d+)")
      if mv then out.move, out.maxMove = tonumber(mv), tonumber(maxMv) end
      for key, value in line:gmatch("(%a%a%a):%s*(%S+)") do stats[key] = value end
      for name, level, max in line:gmatch("(%a[%a ]-)%s+Level:%s*(%S+)%s*/%s*(%S+)") do
        out.classes[#out.classes + 1] = { name = trim(name), level = level, max = max }
      end
      local credits = line:match("CREDITS:%s*(%d+)")
      if credits then out.credits = tonumber(credits) end
      local bank = line:match("BANK:%s*(%d+)")
      if bank then out.bank = tonumber(bank) end
      local weight, maxWeight = line:match("^Weight:%s*(%d+)%s*%(max%s*(%d+)%)")
      if weight then out.weight, out.maxWeight = tonumber(weight), tonumber(maxWeight) end
      out.position = out.position or line:match("^Physical status:%s*(.-)%s*$")
      out.mental = out.mental or line:match("^Mental status%s*:%s*%(%d+%)%s*(.-)%s*$")
      out.speaking = out.speaking or line:match("^Speaking:%s*(.-)%s*$")
    end
  end
  for _, key in ipairs(STATS) do
    if stats[key] then out.stats[#out.stats + 1] = { name = key:upper(), value = stats[key] } end
  end
  return out
end

-- RANK_WIDTH: who pads each player's rank ("[Co-Owner]", "Council Guide") to
-- 18 columns; the player's name is the first word after it.
local RANK_WIDTH = 18

-- whoName(line) -> the player's name ("[Co-Owner]        Rojan Q'Del" -> "Rojan"), or nil.
local function whoName(line)
  if line:sub(RANK_WIDTH, RANK_WIDTH) ~= " " then return nil end
  return line:sub(RANK_WIDTH + 1):match("^(%u[%a'%-]*)")
end

-- who(lines) -> { sections = { { title, people = { { text, name } } } }, online, notes = { text } }
-- Each "---[ Title ]---" line opens a section; "N players online." and the
-- lines after the last list are notes. Announcements name nobody.
local function who(lines)
  local out = { sections = {}, notes = {} }
  local current
  for _, line in ipairs(lines or {}) do
    local title = line:match("^%-+%[ (.-) %]%-+%s*$")
    local text = trim(line)
    if title then
      current = { title = title, people = {}, named = not title:find("Announcement", 1, true) }
      out.sections[#out.sections + 1] = current
    elseif text:match("^%d+ players online") then
      out.online = tonumber(text:match("^(%d+)"))
      out.notes[#out.notes + 1] = text
      current = nil
    elseif text ~= "" and current then
      current.people[#current.people + 1] = { text = text, name = current.named and whoName(line) or nil }
    elseif text ~= "" and #out.sections > 0 then
      out.notes[#out.notes + 1] = text
    end
  end
  return out
end

return { keyword = keyword, inventory = inventory, equipment = equipment, score = score, who = who }
