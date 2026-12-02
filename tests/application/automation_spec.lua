-- AUTO panel use case (src/application/automation.lua): bot loops and
-- settings as keys, each with a tooltip, with recording ports.
local Automation = dofile("src/application/automation.lua")
local settingsRules = dofile("src/domain/settings.lua")

local function make()
  local rec = { calls = {}, prefills = {}, views = {}, values = { automap = true } }
  local running
  rec.bot = {
    start = function(args) rec.calls[#rec.calls + 1] = "start " .. args; running = { kind = args, step = "ponder" }; return true end,
    stop = function() rec.calls[#rec.calls + 1] = "stop"; running = nil; return true end,
    continue = function() rec.calls[#rec.calls + 1] = "continue"; return true end,
    state = function() return running end,
  }
  rec.settings = {
    get = function(key) return rec.values[key] == true end,
    set = function(key, value) rec.values[key] = value; return true end,
  }
  rec.app = Automation.new({ bot = rec.bot, settings = rec.settings, list = settingsRules.list, prompt = "prompt X",
    prefill = function(text) rec.prefills[#rec.prefills + 1] = text end,
    publish = function(view) rec.views[#rec.views + 1] = view end })
  rec.last = function() return rec.views[#rec.views] end
  return rec
end

do -- open: the bot is idle, every setting is a switch with an English name and tooltip
  local rec = make()
  rec.app.open()
  local v = rec.last()
  assert(v.open and v.bot.running == false and v.bot.status == "idle")
  assert(#v.loops == 5 and v.loops[1].id == "research" and v.loops[1].tip:find("90%%"))
  assert(#v.settings == #settingsRules.list)
  for _, s in ipairs(v.settings) do assert(s.name and s.tip and type(s.on) == "boolean", s.key) end
  local automap
  for _, s in ipairs(v.settings) do if s.key == "automap" then automap = s end end
  assert(automap.on == true and automap.name == "AUTOMAP")
  assert(rec.app.poll() == false, "nothing moved")
  rec.bot.start("ponder")
  assert(rec.app.poll() == true and rec.last().bot.status == "ponder: ponder")
  assert(rec.app.op("close") == true and rec.last().open == false)
  rec.bot.stop()
  assert(rec.app.poll() == false, "closed: nothing published")
  assert(rec.app.op("open") == true and rec.last().open)
  print("PASS: the AUTO panel lists loops and switches with names and tooltips")
end

do -- loops start, stop and continue; STUDY and LOOP need an object, so they prefill
  local rec = make()
  assert(rec.app.op("loop", "research") == true and rec.calls[1] == "start research")
  assert(rec.last().bot.running == true and rec.last().bot.status == "research: ponder")
  assert(rec.app.op("loop", "study") == true and rec.prefills[1] == "lotj-bot study ")
  assert(rec.app.op("loop", "custom") == true and rec.prefills[2] == "lotj-bot loop ")
  assert(rec.app.op("loop", "build") == true and rec.prefills[3] == "lotj-bot build ", "UTIL-06")
  assert(rec.app.op("continue") == true and rec.calls[#rec.calls] == "continue")
  assert(rec.app.op("stop") == true and rec.last().bot.running == false)
  assert(rec.app.op("loop", "nope") == false and rec.app.op("nope") == false)
  assert(rec.last().setup[1].id == "prompt" and rec.last().setup[1].tip)
  assert(rec.app.op("setup", "prompt") == true and rec.prefills[#rec.prefills] == "prompt X")
  assert(rec.app.op("setup", "nope") == false)
  print("PASS: loop keys start, stop, continue or prefill")
end

do -- a switch flips its setting; an unknown one does nothing
  local rec = make()
  assert(rec.app.op("toggle", "automap") == true and rec.values.automap == false)
  assert(rec.app.op("toggle", "session_log") == true and rec.values.session_log == true)
  assert(rec.app.op("toggle", "nope") == false)
  rec.bot.state = function() return { kind = "ponder", paused = true } end
  rec.app.refresh()
  assert(rec.last().bot.status == "ponder (paused)")
  print("PASS: switches flip their setting; the status follows the bot")
end
