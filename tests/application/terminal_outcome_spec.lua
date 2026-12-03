-- DECK-29: each echoed command gets its outcome (ok / incomplete / fail) and
-- the game's answer when its prompt arrives (src/application/terminal.lua with
-- src/domain/command-outcome.lua). Every line is heard, the ones a
-- subscriber kept off the RP LOG too, so the hover shows the real answer.
local rules = dofile("src/domain/terminal-buffer.lua")
local outcome = dofile("src/domain/command-outcome.lua")
local application = dofile("src/application/terminal.lua")

local PROMPT = "<100hp 100mv>"
local function make()
  local published, timers = {}, {}
  local app = application.new({
    rules = rules, outcome = outcome,
    isPrompt = function(line) return line == PROMPT end,
    publish = function(message) published[#published + 1] = message end,
    schedule = function(ms, fn) timers[#timers + 1] = { ms = ms, fn = fn }; return true end,
    run = function() end,
  })
  local function fire(ms)
    local list = timers
    timers = {}
    for _, timer in ipairs(list) do
      if not ms or timer.ms == ms then timer.fn() else timers[#timers + 1] = timer end
    end
  end
  local function last(event)
    for i = #published, 1, -1 do if published[i].event == event then return published[i] end end
  end
  return app, published, fire, last
end

do -- the answer between the echo and the prompt decides; the hover gets its text
  local app, published, fire, last = make()
  app.submit("tell bob hi")
  fire(40)
  local echo = published[1].lines[1]
  app.heard("They aren't here.")
  app.heard(PROMPT)
  local message = last("outcome")
  assert(message and message.id == echo.id and message.outcome == "fail" and message.answer == "They aren't here.")
  app.ready()
  local entry = last("reset").lines[1]
  assert(entry.outcome == "fail" and entry.answer == "They aren't here.", "the scrollback keeps it")
  print("PASS: a refused command turns red with the game's answer")
end

do -- an answer before the batch left: the echo goes out already coloured
  local app, published, fire, last = make()
  app.submit("get")
  app.heard("Get what?")
  app.heard(PROMPT)
  assert(last("outcome") == nil, "no separate message for a line still in the batch")
  fire(40)
  local echo = published[1].lines[1]
  assert(echo.outcome == "incomplete" and echo.answer == "Get what?")
  print("PASS: an echo still in the batch carries its outcome")
end

do -- no answer: ok with an empty answer; a prompt before any command is ignored
  local app, _, fire, last = make()
  app.heard(PROMPT)
  app.heard("A breeze blows.")
  app.submit("save")
  fire(40)
  app.heard(PROMPT)
  local message = last("outcome")
  assert(message.outcome == "ok" and message.answer == "")
  print("PASS: a silent command is ok")
end

do -- commands in flight: each prompt closes the oldest; ';' waits for every prompt
  local app, published, fire, last = make()
  app.submit("n;n")
  app.submit("get")
  fire(40)
  local first, second = published[1].lines[1].id, published[1].lines[2].id
  app.heard("Alas, you cannot go that way.")
  app.heard(PROMPT)
  assert(last("outcome") == nil, "n;n waits for its second prompt")
  app.heard("Alas, you cannot go that way.")
  app.heard(PROMPT)
  local message = last("outcome")
  assert(message.id == first and message.outcome == "fail"
    and message.answer == "Alas, you cannot go that way.\nAlas, you cannot go that way.")
  app.heard("Get what?")
  app.heard(PROMPT)
  message = last("outcome")
  assert(message.id == second and message.outcome == "incomplete")
  print("PASS: prompts close commands in order")
end

do -- no prompt: the command closes after ANSWER_MS with what came
  local app, _, fire, last = make()
  app.submit("look")
  fire(40)
  app.heard("You do not see that here.")
  fire(application.ANSWER_MS)
  local message = last("outcome")
  assert(message and message.outcome == "fail")
  app.heard(PROMPT)
  fire(application.ANSWER_MS)
  assert(last("outcome") == message, "closed once")
  print("PASS: a command without a prompt closes on the timer")
end

do -- a plugin command typed in the bar runs locally: ok, nothing waits for the game
  local app, _, fire, last = make()
  app.submit("lotj-layout full")
  assert(app.command("lotj-layout", "full") == false)
  fire(40)
  app.submit("get")
  fire(40)
  app.heard("Get what?")
  app.heard(PROMPT)
  local message = last("outcome")
  assert(message.outcome == "incomplete", "the next prompt is the game command's")
  print("PASS: plugin commands do not take a prompt")
end

do -- without the outcome rules nothing changes
  local published = {}
  local app = application.new({ rules = rules, publish = function(m) published[#published + 1] = m end,
    schedule = function() return false end, run = function() end })
  app.submit("look")
  app.heard("Huh?")
  app.heard(PROMPT)
  assert(#published == 1 and published[1].lines[1].outcome == nil)
  app.submit("lotj-layout full")
  assert(app.command("lotj-layout", "full") == false, "a plugin command still echoes once")
  print("PASS: outcome is optional")
end
