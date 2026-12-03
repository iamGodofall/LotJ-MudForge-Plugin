-- Tutorial use case spec (src/application/tutorial.lua, ONB-01).
local application = dofile("src/application/tutorial.lua")
local rules = dofile("src/domain/tutorial.lua")

local function setup(saved, online)
  local log = { sent = {}, prefill = {}, holocron = {}, open = {}, shown = 0, hidden = 0, messages = {} }
  local app = application.new({
    rules = rules,
    load = function() return saved end,
    save = function(progress) log.saved = progress end,
    send = function(command) log.sent[#log.sent + 1] = command; return online ~= false end,
    prefill = function(text) log.prefill[#log.prefill + 1] = text end,
    holocron = function(topic) log.holocron[#log.holocron + 1] = topic end,
    open = function(target) log.open[#log.open + 1] = target end,
    show = function() log.shown = log.shown + 1 end,
    hide = function() log.hidden = log.hidden + 1 end,
    publish = function(message) log.messages[#log.messages + 1] = message end,
  })
  log.step = function() return log.messages[#log.messages].step end
  return app, log
end

do -- first load opens; skipped and done stay closed
  local app, log = setup(nil)
  assert(app.start() and log.shown == 1 and log.saved.status == "active")
  local skipped = setup({ status = "skipped", step = 3 })
  assert(not skipped.start())
  local done = setup({ status = "done" })
  assert(not done.start())
  print("PASS: auto open on first load only")
end

do -- every action kind
  local app, log = setup({ status = "active", step = 2 })
  app.ready()
  assert(log.step().id == "look")
  assert(app.act(1) and log.sent[1] == "look" and log.step().actions[1].tried)
  app.move(1)
  assert(app.act(1) and log.prefill[1] == "north")
  assert(app.act(2) and log.holocron[1] == "NORTH")
  app.move(4)
  assert(log.step().id == "plugin" and app.act(2) and log.open[1] == "datapad")
  assert(not app.act(9) and not app.act(nil))
  app.move("x")
  assert(log.step().id == "plugin", "a bad delta stays")
  print("PASS: send, prefill, holocron and open")
end

do -- offline: nothing ticked
  local app, log = setup({ status = "active", step = 2 }, false)
  assert(not app.act(1) and log.messages[#log.messages].event == "offline")
  assert(not app.progress().tried["look:1"])
  print("PASS: offline sends nothing and ticks nothing")
end

do -- skip, finish, resume, restart
  local app, log = setup({ status = "active", step = 4 })
  app.skip()
  assert(log.hidden == 1 and log.saved.status == "skipped")
  app.resume()
  assert(log.shown == 1 and log.saved.status == "active" and log.saved.step == 4)
  app.finish()
  assert(log.hidden == 2 and log.saved.status == "done")
  app.resume("  restart now")
  assert(log.saved.step == 1 and log.saved.status == "active" and log.shown == 2)
  app.resume(7)
  assert(log.saved.step == 1, "a non-string argument resumes")
  print("PASS: skip, finish, resume and restart")
end

do -- I18N-02: the step goes out in the interface language, English by default
  local I18n = dofile("src/domain/i18n.lua")
  local i18n = I18n.new({ locales = { en = dofile("src/domain/locale-en.lua"), ["pt-BR"] = dofile("src/domain/locale-pt-BR.lua") },
    interpolate = dofile("src/domain/i18n-interpolate.lua") })
  local posted = {}
  local Tutorial = dofile("src/application/tutorial.lua")
  local function make(t)
    return Tutorial.new({ rules = dofile("src/domain/tutorial.lua"), load = function() return { step = 2, status = "active" } end,
      save = function() end, publish = function(message) posted[#posted + 1] = message end, t = t })
  end
  make(i18n.t).ready()
  assert(posted[1].step.title == "LOOK AROUND" and posted[1].step.actions[1].label == "LOOK", "en: the domain's text")
  i18n.setLocale("pt-BR")
  make(i18n.t).ready()
  assert(posted[2].step.title == "OLHE EM VOLTA" and posted[2].step.actions[2].label == "SAÍDAS")
  assert(posted[2].step.body:find("LOOK descreve a sala", 1, true), "commands stay as the player types them")
  print("PASS: tutorial steps in the interface language")
end
