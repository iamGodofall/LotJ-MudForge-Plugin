-- Game state use case (src/application/game-state.lua) with recording ports:
-- GMCP facts, status command answers, probes and per-character storage.
local gates = dofile("src/domain/flight-gates.lua")
local status = dofile("src/adapters/text/status-output.lua")
local GameState = dofile("src/application/game-state.lua")

local function make(options)
  options = options or {}
  local rec = { sends = {}, saved = {}, timers = {} }
  local needed = options.needed or { position = true, holds = true, wields = true, aboard = true }
  rec.app = GameState.new({
    ship = gates.ship,
    parsers = status,
    needed = function() return needed end,
    load = function() return options.stored end,
    save = function(data) rec.saved[#rec.saved + 1] = data; return true end,
    changed = function() rec.changed = (rec.changed or 0) + 1 end,
    send = function(command) rec.sends[#rec.sends + 1] = command; return options.online ~= false end,
    schedule = function(ms, callback)
      if options.noTimers then return nil end
      local timer = { ms = ms, callback = callback }
      rec.timers[#rec.timers + 1] = timer
      return function() timer.cancelled = true end
    end,
  })
  -- fire(ms): run the newest live timer of that length.
  function rec.fire(ms)
    for i = #rec.timers, 1, -1 do
      local timer = rec.timers[i]
      if timer.ms == ms and not timer.cancelled and not timer.fired then
        timer.fired = true
        return timer.callback()
      end
    end
    error("no live timer of " .. ms .. " ms")
  end
  function rec.lines(list)
    local marks = {}
    for i, line in ipairs(list) do marks[i] = rec.app.readLine(line) end
    return marks
  end
  return rec
end

local WINDOW, THROTTLE = GameState.WINDOW_MS, GameState.THROTTLE_MS

do -- GMCP facts
  local rec = make()
  local facts = rec.app.facts()
  assert(facts.aboard == nil and facts.combat == nil and facts.exits == nil, "nothing known before GMCP")
  rec.app.observe("Ship.Info", { hull = 10, piloting = true })
  facts = rec.app.facts()
  assert(facts.aboard == true and facts.piloting == true and facts.space == false)
  rec.app.observe("Ship.Info", { posX = 1 })
  assert(rec.app.facts().space == true and rec.app.facts().piloting == true, "partial packets keep the last values")
  rec.app.observe("Ship.Info", {})
  facts = rec.app.facts()
  assert(facts.aboard == false and facts.piloting == false and facts.space == false, "off the ship")
  rec.app.observe("Char.Enemy", { name = "&RA Gamorrean guard" })
  assert(rec.app.facts().combat == true)
  rec.app.observe("Char.Enemy", {})
  assert(rec.app.facts().combat == false)
  rec.app.observe("Room.Info", { vnum = 1, exits = { north = 2, east = 3 } })
  assert(rec.app.facts().exits == 2)
  rec.app.observe("Room.Info", { vnum = 1, name = "Hall" })
  assert(rec.app.facts().exits == 2, "a packet without exits keeps them")
  rec.app.observe("Room.Info", { vnum = 2, exits = { "south" } })
  assert(rec.app.facts().exits == 1)
  rec.app.observe("Char.Vitals", { hp = 10, maxHp = 20 })
  rec.app.observe("Other.Package", { x = 1 })
  assert(#rec.sends == 0 and #rec.saved == 0, "GMCP alone sends and saves nothing")
  print("PASS: GMCP gives ship, combat and exit facts")
end

do -- login probes the unknown facts that actions need, one at a time
  local rec = make()
  rec.app.observe("Char.Info", { name = "Kel" })
  assert(rec.saved[1].character == "Kel")
  assert(#rec.sends == 1 and rec.sends[1] == "score", "one probe at a time")
  local p = rec.app.pending()
  assert(#p == 3 and p[1] == "score" and p[2] == "inventory" and p[3] == "equipment")
  local marks = rec.lines({ "Ana waves.", "Score for Kel.", "You are standing.", "", "<prompt>" })
  assert(marks[1] == false and marks[2] == true and marks[3] == true and marks[4] == false and marks[5] == false,
    "only the answer lines are marked")
  assert(rec.app.facts().position == "standing" and rec.saved[#rec.saved].position == "standing")
  assert(#rec.sends == 1, "the next probe waits for the throttle")
  rec.fire(THROTTLE)
  assert(rec.sends[2] == "inventory")
  rec.lines({ "You are carrying:", "     a comlink" })
  assert(rec.app.facts().holds == nil, "holds needs both inventory and equipment")
  rec.fire(WINDOW) -- the answer ended with no further line
  rec.fire(THROTTLE)
  assert(rec.sends[3] == "equipment")
  rec.lines({ "You are using:", "<wielded>   a blaster pistol", "<prompt>" })
  local facts = rec.app.facts()
  assert(facts.wields == true and #facts.holds == 2 and facts.holds[1] == "a comlink" and facts.holds[2] == "a blaster pistol")
  rec.fire(THROTTLE)
  assert(#rec.sends == 3 and #rec.app.pending() == 0)
  rec.app.observe("Char.Info", { name = "Kel" })
  assert(#rec.sends == 3, "the same character again is not a new login")
  print("PASS: login probes score, inventory and equipment with a throttle")
end

do -- skills: practice is probed when an action needs a skill, and its answer is kept
  local rec = make({ needed = { skills = true } })
  rec.app.observe("Char.Info", { name = "Testchar" })
  assert(rec.sends[1] == "practice", "the skill list is the only probe")
  local marks = rec.lines({
    "------------------------------------Skills ------------------------------------",
    "                 aid  20%                   beg  20%             first aid  20%",
    "To see a shorter practice list, type PRACTICE <class name>.", "Health: 100%  Movement: 100%" })
  assert(marks[3] == true and marks[4] == false, "the hint is hidden with the answer; the prompt ends it")
  assert(rec.changed == 1, "a learned fact redraws the screen")
  local skills = rec.app.facts().skills
  assert(skills.aid and skills["first aid"] and not skills.search)
  assert(rec.saved[#rec.saved].skills["first aid"], "saved for the character")
end

do -- a class-filtered practice adds to the learned skills; a full one replaces them (live 2026-12-03)
  local rec = make({ needed = {} })
  rec.app.observe("Char.Info", { name = "Testchar" })
  local function practice(rows)
    local lines = { "------------------------------------Skills ------------------------------------" }
    for _, row in ipairs(rows) do lines[#lines + 1] = row end
    lines[#lines + 1] = "To see a shorter practice list, type PRACTICE <class name>."
    lines[#lines + 1] = "Health: 100%  Movement: 100%"
    rec.lines(lines)
  end
  rec.app.command("practice")
  practice({ "                 aid  20%                   beg  20%                 throw  20%" })
  rec.app.command("PRACTICE combat")
  practice({ "               throw  25%                  kick  20%" })
  local skills = rec.app.facts().skills
  assert(skills.aid and skills.beg, "practice combat keeps the other classes")
  assert(skills.throw and skills.kick, "and adds what the class lists")
  assert(rec.saved[#rec.saved].skills.beg, "the merged set is saved")
  rec.app.command("prac medical")
  practice({ "                 aid  20%" })
  assert(rec.app.facts().skills.kick, "an abbreviated filter merges too")
  rec.app.command("practice")
  practice({ "                 aid  20%" })
  skills = rec.app.facts().skills
  assert(skills.aid and not skills.kick and not skills.beg, "a full practice replaces the set")
  rec.app.command("practice combat")
  rec.app.command("look")
  practice({ "               throw  20%" })
  assert(rec.app.facts().skills.throw and rec.app.facts().skills.aid,
    "a command typed before the answer arrives does not change what it answers")
  practice({ "                beg  20%" })
  assert(not rec.app.facts().skills.aid, "the filter is used once: the next answer is a full list")
  rec.app.command(nil)
  print("PASS: a class-filtered practice merges into the learned skills")
end

do -- an unanswered probe closes after the window; nothing else is sent on its own
  local rec = make()
  rec.app.observe("Char.Info", { name = "Kel" })
  rec.fire(WINDOW)
  assert(#rec.sends == 1)
  rec.fire(THROTTLE)
  assert(rec.sends[2] == "inventory")
  local marks = rec.lines({ "Score for Kel.", "You are sitting.", "" })
  assert(marks[1] == false and marks[2] == false, "an answer the plugin did not ask for is learned, not marked")
  assert(rec.app.facts().position == "sitting")
  print("PASS: unanswered probes time out; typed status commands still teach")
end

do -- stored facts per character
  local stored = { character = "Kel", position = "resting", carried = { "a datapad" }, worn = {}, wields = false }
  local rec = make({ stored = stored })
  local facts = rec.app.facts()
  assert(facts.holds[1] == "a datapad" and facts.wields == false)
  -- The posture is live: a stored one is stale after a reload (live 2026-12-03:
  -- STAND while standing), so it is learned again from score or a posture line.
  assert(facts.position == nil, "the stored posture is not trusted")
  rec.app.observe("Char.Info", { name = "Kel" })
  assert(#rec.sends == 1 and rec.sends[1] == "score", "only the posture is asked again")
  rec.app.observe("Char.Info", { name = "Ana" })
  assert(rec.app.facts().position == nil, "another character's facts are dropped")
  assert(rec.saved[#rec.saved].character == "Ana" and rec.saved[#rec.saved].position == nil)
  local other = make({ stored = "garbage" })
  assert(other.app.facts().position == nil)
  print("PASS: learned facts are kept per character")
end

do -- only needed facts are probed at login; refresh asks for all of them
  local rec = make({ needed = { aboard = true } })
  rec.app.observe("Char.Info", { name = "Kel" })
  assert(#rec.sends == 0, "no action needs a status fact")
  rec.app.refresh()
  assert(rec.sends[1] == "score" and #rec.app.pending() == 4)
  rec.app.refresh()
  assert(#rec.app.pending() == 4, "a queued probe is not queued twice")
  print("PASS: refresh probes every status command")
end

do -- offline, or without timers: no queue left behind
  local rec = make({ online = false })
  rec.app.refresh()
  assert(#rec.sends == 1 and #rec.app.pending() == 0, "a failed send drops the probes")
  local still = make({ noTimers = true })
  still.app.refresh()
  assert(#still.sends == 1)
  still.lines({ "Score for Kel.", "You are standing.", "" })
  assert(#still.sends == 1 and #still.app.pending() == 0, "without a throttle timer the rest is dropped")
  print("PASS: probes stop when the game or the timers are unavailable")
end

do -- a posture line updates the position at once
  local rec = make()
  assert(rec.app.readLine("You sit down and rest.") == false)
  assert(rec.app.facts().position == "resting" and rec.changed == 1)
  rec.app.readLine("You rest.")
  assert(rec.changed == 1, "the same position: no change")
  rec.app.readLine("You stand up.")
  assert(rec.app.facts().position == "standing" and rec.saved[#rec.saved].position == "standing")
  assert(rec.app.facts().roomFlags == nil, "no room seen: unknown")
  rec.app.roomFlags({ hotel = true })
  assert(rec.app.facts().roomFlags.hotel == true)
  rec.app.roomFlags("junk")
  assert(rec.app.facts().roomFlags == nil)
  print("PASS: posture lines move the position; room flags come from the room card")
end
