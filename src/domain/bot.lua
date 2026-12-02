-- Bot rules (UTIL-01/02): what LotJ lets a client automate and the game
-- lines each loop answers to. Pure.
--
-- HELP BOTTING: a player away from the screen may automate ONLY these
-- skills, and only while the game's `bot` command runs (2 hours, then a
-- 30-minute cooldown): buildship, decrypt_file, develop, encrypt_file,
-- makearmor, ponder, research, secure, slice, study.
-- The lines come from LotJ/lotj-mudlet-ui (src/triggers/autoresearch and
-- src/triggers/extras: study, ponder, bot_halt, bot_resume).

local ALLOWED = {
  buildship = true, decrypt_file = true, develop = true, encrypt_file = true, makearmor = true,
  ponder = true, research = true, secure = true, slice = true, study = true,
}

-- Research a skill below this (upstream autoresearch: pct < 90).
local RESEARCH_BELOW = 90

local LINES = {
  research = {
    ["You finish your studies and feel much more skilled."] = "again",
    ["You study for hours on end, but fail to gather any knowledge."] = "again",
    ["You search and search but can't find that information."] = "next",
    ["You can't learn about that in books. Go find a teacher."] = "next",
    ["You can't learn any more about that from books!"] = "next",
    ["You can't learn smuggling skills from a book!"] = "next",
    ["You aren't going to learn that from a book. Go find a Wookiee!"] = "next",
    ["You can't learn bounty hunting skills from a book!"] = "next",
    ["Go learn it the hard way, sissy."] = "next",
    ["You're not going to learn force spells from a book. Trust me."] = "next",
    ["You cannot learn more about that from books."] = "next",
    ["You can't learn more about that from books."] = "next",
    ["You are interrupted and fail to finish your studies..."] = "interrupted",
  },
  study = {
    ["After some time studying you feel you know more."] = "again",
    ["You study it for some time, but fail to learn anything about it."] = "again",
  },
  ponder = {
    ["You ponder for some time, but fail to figure anything out."] = "again",
    ["You ponder for some time, and things seem clearer."] = "again",
  },
  -- UTIL-06: LotJCommunity Autobuildship 2.0 (autobuildship.continue,
  -- .GetNewComponent, .done). Upstream drops and takes components here;
  -- HELP BOTTING allows only buildship, so the loop pauses instead.
  build = {
    ["You finish modifying the ship."] = "again",
    ["Where to begin? It all looks so complex..."] = "again",
    ["You don't have a component like that."] = "noComponent",
    ["You don't see a ship like that nearby to work on."] = "shipDone",
  },
}
-- Lines a loop reads by pattern (Lua patterns of the upstream regexes).
local PATTERNS = {
  build = {
    { "^Your .+ doesn't need any more of that%.$", "nextPart" },
    { "^Your .+ doesn't need any of that%.$", "nextPart" },
    { "^You step away from your finished ", "shipDone" },
  },
}
-- HELP BUILDSHIP: the parts, in the upstream order.
local PARTS = { hull = "circuits", circuits = "weapons", weapons = "engines", engines = "hull" }
-- Every loop: the bot time limit and its end, and a copyover (the game's
-- announcement: "If you are in the middle of a skill, just restart it after
-- the copyover"; seen live 2026-12-02, it interrupted a ponder).
local BOT_LINES = {
  ["Botting time limit reached."] = "halt",
  ["You may now bot again."] = "resume",
  ["Copyover recovery complete."] = "again",
  -- UTIL-03: the cooldown sets AFK (HELP BOTTING); upstream extras/afk and
  -- extras/not_afk track it so bot_resume can turn it off first.
  ["You are now afk."] = "afk",
  ["You must turn off AFK first! Type AFK to toggle it off."] = "afk",
  ["You are no longer afk."] = "notAfk",
}

local function trim(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end

-- allowed(command): the command's verb is a skill HELP BOTTING lets a client automate.
local function allowed(command)
  if type(command) ~= "string" then return false end
  local verb = command:match("^%s*(%S+)")
  return verb ~= nil and ALLOWED[verb:lower()] == true
end

-- researchQueue(lines): the practice answer's skills under 90%, research
-- itself first (it speeds up the others), then in the list's order.
local function researchQueue(lines)
  local queue = {}
  for _, line in ipairs(lines or {}) do
    for name, pct in line:gmatch("(%S[^%%]-)%s%s+(%d+)%%") do
      name = trim(name):lower()
      local low = tonumber(pct) < RESEARCH_BELOW
      if low and name == "research" then table.insert(queue, 1, name) elseif low then queue[#queue + 1] = name end
    end
  end
  return queue
end

-- reading(kind, line): what the line means to a loop of that kind:
-- "again" | "next" | "interrupted" | "halt" | "resume" | "afk" | "notAfk" |
-- "nextPart" | "noComponent" | "shipDone" (build) | nil.
local function reading(kind, line)
  if type(line) ~= "string" then return nil end
  line = trim(line)
  local own = LINES[kind]
  local found = BOT_LINES[line] or (own and own[line])
  for _, rule in ipairs(PATTERNS[kind] or {}) do found = found or (line:find(rule[1]) and rule[2]) end
  return found or nil
end

-- nextPart(part): the buildship part after this one (hull, circuits, weapons, engines).
local function nextPart(part) return PARTS[part] end

return { ALLOWED = ALLOWED, allowed = allowed, researchQueue = researchQueue, reading = reading, nextPart = nextPart }
