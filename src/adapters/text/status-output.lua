-- Status command output (deck requirements): turns the answer of a
-- read-only status command into facts for src/application/game-state.lua.
-- Each parser: starts(line) -> the line opens the answer; part(line) -> the
-- line still belongs to it; facts(lines) -> what the answer says.
--   inventory  "You are carrying:" then indented item lines   -> { carried = { names } }
--   equipment  "You are using:" then "<slot>  item" lines      -> { worn = { names }, wields }
--   score      "Score for ..." then lines up to a blank line   -> { position }
-- The layouts follow SMAUG, which LotJ derives from; none was recorded from
-- LotJ yet (tests/fixtures/status-output is synthetic), so a mismatch only
-- leaves the fact unknown and the lines shown.

local POSITIONS = { standing = true, resting = true, sitting = true, sleeping = true }

local function clean(text)
  return (text:gsub("&.", ""):gsub("^%(%d+%)%s*", ""):gsub("%s+$", ""))
end

local function nothing(line) return line:match("^%s+Nothing%.?%s*$") ~= nil end

local inventory = {
  starts = function(line) return line:match("^You are carrying:") ~= nil end,
  part = function(line) return line:match("^%s+%S") ~= nil end,
  facts = function(lines)
    local carried = {}
    for i = 2, #lines do
      if not nothing(lines[i]) then carried[#carried + 1] = clean(lines[i]:gsub("^%s+", "")) end
    end
    return { carried = carried }
  end,
}

local equipment = {
  starts = function(line) return line:match("^You are using:") ~= nil end,
  part = function(line) return line:match("^<[^>]+>%s+%S") ~= nil or nothing(line) end,
  facts = function(lines)
    local worn, wields = {}, false
    for i = 2, #lines do
      local slot, name = lines[i]:match("^<([^>]+)>%s*(.-)%s*$")
      if slot then worn[#worn + 1], wields = clean(name), wields or slot:find("wield") ~= nil end
    end
    return { worn = worn, wields = wields }
  end,
}

local score = {
  starts = function(line) return line:match("^%s*Score for ") ~= nil end,
  part = function(line) return line:match("%S") ~= nil end,
  facts = function(lines)
    for _, line in ipairs(lines) do
      -- LotJ (live 2026-12-02): "Physical status: You are standing."
      local word = (line:match("^%s*You are (%a+)%.") or line:match("^Physical status:%s*You are (%a+)")
        or line:match("Position:%s*(%a+)") or ""):lower()
      if POSITIONS[word] then return { position = word } end
    end
    return {}
  end,
}

-- practice (recorded live on LotJ): "---Skills ---" then rows of up to three
-- "<name>  <n>%" cells, a "---Weapons---" section, then a hint line (kept
-- with the answer, so a probe hides it too).
local SECTION = "^%-%-%-+%a+%s*%-%-%-+%s*$"
local practice = {
  starts = function(line) return line:match("^%-%-%-+Skills%s*%-%-%-+%s*$") ~= nil end,
  part = function(line)
    return line:match(SECTION) ~= nil or line:match("%S%s%s+%d+%%") ~= nil or line:match("^To see a shorter practice list") ~= nil
  end,
  facts = function(lines)
    local skills = {}
    for _, line in ipairs(lines) do
      for name in line:gmatch("(%S[^%%]-)%s+%d+%%") do skills[name:lower()] = true end
    end
    return { skills = skills }
  end,
}

local PARSERS = { inventory = inventory, equipment = equipment, score = score, practice = practice }

-- position(line): the posture a line of ours tells (SMAUG wording, LotJ's base), or nil.
-- LotJ's own wording first (recorded live 2026-12-03,
-- tests/fixtures/status-output/posture-lotj.tsv): waking stands you up, and
-- "If you want to go to sleep, try laying down first." changes nothing.
local POSTURES = {
  { "^You sprawl out haphazardly", "resting" }, { "^You lie back and sprawl out to rest", "resting" },
  { "^You slump over and fall dead asleep", "sleeping" }, { "^You close your eyes and drift into slumber", "sleeping" },
  { "^You wake and climb quickly to your feet", "standing" }, { "^You gather yourself and stand up", "standing" },
  { "^You move quickly to your feet", "standing" },
  { "^You are already sound asleep", "sleeping" }, { "^You are already asleep", "sleeping" },
  { "^You go to sleep", "sleeping" }, { "^You lie down and go to sleep", "sleeping" },
  { "^You sit down and rest", "resting" }, { "^You rest%.", "resting" }, { "^You are already resting", "resting" },
  { "^You wake and sit up", "sitting" }, { "^You sit down%.", "sitting" }, { "^You are already sitting", "sitting" },
  { "^You wake and stand up", "standing" }, { "^You stand up", "standing" }, { "^You are already standing", "standing" },
}
local function position(line)
  if type(line) ~= "string" then return nil end
  for _, entry in ipairs(POSTURES) do
    if line:match(entry[1]) then return entry[2] end
  end
  return nil
end

return {
  COMMANDS = { "score", "inventory", "equipment", "practice" },
  -- The facts each command answers (see src/domain/requirements.lua).
  FACTS = { score = { "position" }, inventory = { "holds" }, equipment = { "holds", "wields" }, practice = { "skills" } },
  parser = function(command) return PARSERS[command] end,
  position = position,
}
