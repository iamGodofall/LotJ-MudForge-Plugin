-- Own terminal use case (src/application/terminal.lua): batches game lines
-- for the widget, retracts lines the room panel claims later, echoes and
-- runs typed commands, and hides the echo after a password prompt.
local rules = dofile("src/domain/terminal-buffer.lua")
local application = dofile("src/application/terminal.lua")

local function make(scheduleWorks)
  local published, timers, ran = {}, {}, {}
  local app = application.new({
    rules = rules, limit = 50,
    publish = function(message) published[#published + 1] = message end,
    schedule = function(ms, fn)
      if not scheduleWorks then return false end
      timers[#timers + 1] = { ms = ms, fn = fn }
      return true
    end,
    run = function(command) ran[#ran + 1] = command end,
  })
  local function fire()
    local list = timers
    timers = {}
    for _, timer in ipairs(list) do timer.fn() end
  end
  return app, published, ran, fire, timers
end

do -- lines are batched in one message per timer
  local app, published, _, fire, timers = make(true)
  local a = app.reserve()
  app.line("\27[31mRed\27[0m", a, "Red")
  app.line("plain", nil, "plain")
  assert(#published == 0 and #timers == 1, "one timer for the batch")
  fire()
  assert(#published == 1 and published[1].event == "lines")
  local lines = published[1].lines
  assert(#lines == 2 and lines[1].id == a and lines[1].text == "\27[31mRed\27[0m" and lines[2].id == a + 1)
  assert(lines[1].kind == nil)
  fire()
  assert(#published == 1, "an empty batch publishes nothing")
  print("PASS: game lines reach the widget in batches with their ids")
end

do -- a command sent in answer to a line shows after that line
  local app, published, _, fire = make(true)
  local id = app.reserve()
  app.submit("ponder")
  app.line("You ponder for some time.", id, "You ponder for some time.")
  fire()
  local lines = published[1].lines
  assert(lines[1].text == "You ponder for some time." and lines[2].text == "ponder", "the batch is in id order")
  print("PASS: an answer to a line comes after it")
end

do -- no timer (disconnected): the batch goes at once
  local app, published = make(false)
  app.line("now", nil, "now")
  assert(#published == 1 and published[1].lines[1].text == "now")
  print("PASS: without a timer each line is published at once")
end

do -- retract: pending lines vanish quietly, shown lines are retracted on the page
  local app, published, _, fire = make(true)
  local shown = app.reserve()
  app.line("shown", shown, "shown")
  fire()
  local pending = app.reserve()
  app.line("pending", pending, "pending")
  app.line("kept", nil, "kept")
  assert(app.retract({ shown, pending, 999 }) == 2)
  assert(published[#published].event == "retract" and #published[#published].ids == 1
    and published[#published].ids[1] == shown)
  fire()
  local lines = published[#published].lines
  assert(#lines == 1 and lines[1].text == "kept", "the pending line never reaches the page")
  local before = #published
  assert(app.retract({ pending }) == 0 and app.retract(nil) == 0 and #published == before)
  print("PASS: retracted lines leave the scrollback and the page")
end

do -- ready: the whole scrollback, pending lines included, in one reset
  local app, published, _, fire = make(true)
  app.line("one", nil, "one")
  fire()
  app.line("two", nil, "two")
  app.ready()
  local reset = published[#published]
  assert(reset.event == "reset" and #reset.lines == 2 and reset.lines[2].text == "two" and reset.secret == false)
  fire()
  assert(published[#published] == reset, "nothing left to flush")
  print("PASS: a page that opens gets the whole scrollback")
end

do -- typed commands: echoed and run; empty lines run without an echo
  local app, published, ran, fire = make(true)
  app.submit("look")
  app.submit("")
  app.submit(nil)
  fire()
  assert(ran[1] == "look" and ran[2] == "" and ran[3] == "")
  local lines = published[#published].lines
  assert(#lines == 1 and lines[1].text == "look" and lines[1].kind == "echo")
  print("PASS: commands are echoed and run")
end

do -- after a password prompt the next command is secret: no echo
  local app, published, ran, fire = make(true)
  app.line("Password: ", nil, "Password: ")
  assert(published[#published].event == "secret" and published[#published].on == true)
  app.ready()
  assert(published[#published].secret == true)
  app.submit("hunter2")
  assert(ran[1] == "hunter2" and published[#published].event == "secret" and published[#published].on == false)
  app.submit("look")
  fire()
  for _, message in ipairs(published) do
    for _, line in ipairs(message.lines or {}) do assert(line.text ~= "hunter2", "the password is never shown") end
  end
  print("PASS: a password is never echoed")
end

do -- before login nothing typed is echoed (a password prompt the check missed)
  local loggedIn, published, ran = false, {}, {}
  local app = application.new({
    rules = rules, limit = 50,
    publish = function(message) published[#published + 1] = message end,
    schedule = function() return false end,
    run = function(command) ran[#ran + 1] = command end,
    echo = function() return loggedIn end,
  })
  app.submit("Maxi")
  app.submit("hunter2")
  assert(ran[1] == "Maxi" and ran[2] == "hunter2" and #published == 0, "login answers are not echoed")
  loggedIn = true
  app.submit("look")
  assert(published[1].lines[1].text == "look" and published[1].lines[1].kind == "echo")
  print("PASS: commands are echoed only once the game has logged the player in")
end

do -- note(text): the plugin's own message, marked as a note
  local app, published = make(false)
  app.note("LOTJ layout · the whole deck on screen")
  app.note("")
  app.note(nil)
  assert(#published == 1 and published[1].lines[1].kind == "note" and published[1].lines[1].text:find("^LOTJ layout"))
  print("PASS: plugin notes reach the RP LOG")
end

do -- plugin commands echo the same way wherever they were typed (live 2026-12-03: /cgradient, /lotj-paste)
  local app, published = make(false)
  local function echoes()
    local out = {}
    for _, m in ipairs(published) do
      for _, entry in ipairs(m.lines or {}) do if entry.kind == "echo" then out[#out + 1] = entry.text end end
    end
    return out
  end
  app.submit('/cgradient "Hi there" #ff0000 #0000ff')
  assert(app.command("cgradient", '"Hi there"  #ff0000 #0000ff') == false, "typed in the deck bar: already echoed")
  assert(#echoes() == 1)
  assert(app.command("lotj-paste", " escape &Rred ") == true, "typed in MudForge's own prompt: echoed now")
  local list = echoes()
  assert(#list == 2 and list[2] == "/lotj-paste escape &Rred", list[2])
  assert(app.command("lotj-layout", "") == true and echoes()[3] == "/lotj-layout")
  app.submit("LOTJ-REFRESH")
  assert(app.command("lotj-refresh", "") == false, "the name is not case-sensitive")
  assert(app.command("lotj-refresh", "") == true, "each submit answers one run")
  print("PASS: plugin commands echo once, typed in the deck bar or in MudForge's prompt")
end

do -- echoed(count): the last echoes the RP LOG holds, with whether the page was sent them (lotj-debug echo)
  local app, _, _, fire = make(true)
  app.submit("look")
  app.line("A room.", app.reserve(), "A room.")
  app.submit("/cgradient x")
  local list = app.echoed(5)
  assert(#list == 2 and list[1].text == "look" and list[2].text == "/cgradient x", "oldest first")
  assert(list[1].sent == false and list[2].sent == false, "not sent before the batch goes")
  fire()
  assert(app.echoed(5)[2].sent == true, "sent with the batch")
  for index = 1, 6 do app.submit("say " .. index) end
  fire()
  list = app.echoed(3)
  assert(#list == 3 and list[3].text == "say 6" and list[1].text == "say 4", "the last count")
  assert(type(list[3].id) == "number")
  app.ready()
  assert(app.echoed(1)[1].sent == true, "a scrollback sends them too")
  print("PASS: echoed(count) lists the RP LOG's last echoes for lotj-debug echo")
end
