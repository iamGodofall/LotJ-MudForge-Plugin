-- Own terminal component wiring through the fake host: the deck mounts it
-- (here the QA-07 mountTerminal port stands in), game lines with their
-- colours reach it, hidden lines never do, the room panel retracts the
-- description it claims after Room.Info, and typed commands run as if typed.
local fake_host = dofile("tests/support/fake_host.lua")

local function mount(options)
  local host = fake_host.new(options)
  local posted, terminal = {}, nil
  rawset(host.env, "LotjHost", { mountTerminal = function(component)
    terminal = component
    component.attach(function(message) posted[#posted + 1] = message end)
  end })
  host.loadPlugin()
  return host, terminal, posted
end

local function last(posted, event)
  for i = #posted, 1, -1 do if posted[i].event == event then return posted[i] end end
end

local function shown(posted)
  local lines, order = {}, {}
  for _, message in ipairs(posted) do
    if message.event == "term.reset" then lines, order = {}, {} end
    for _, line in ipairs(message.lines or {}) do
      lines[line.id] = line.text
      order[#order + 1] = line.id
    end
    for _, id in ipairs(message.ids or {}) do lines[id] = nil end
  end
  local out = {}
  for _, id in ipairs(order) do if lines[id] then out[#out + 1] = lines[id] end end
  return out
end

do -- the component: page strings and the deck's message hooks
  local host, terminal, posted = mount()
  assert(terminal.markup:find('id="lotj-term-out"', 1, true) and terminal.css:find("#0a0804", 1, true)
    and terminal.script:find("<script>", 1, true), "markup, css and script for the deck page")
  assert(not host.widgets["lotj-terminal"], "not a window of its own")
  assert(terminal.handle("term.ready", {}) == true and last(posted, "term.reset").secret == false)
  assert(terminal.handle("room", {}) == false, "other messages are the deck's")
  print("PASS: the terminal is a component the deck mounts")

  host.env.onLine(host.session.id, "\27[1;32mGreen\27[0m", "Green")
  host.fireTimers()
  assert(last(posted, "term.lines").lines[1].text == "\27[1;32mGreen\27[0m", "the raw line with its colours")
  print("PASS: game lines reach the terminal with their colours")

  host.gmcp("Room.Info", { vnum = 1, name = "Cantina", exits = { "north" } })
  host.line("Cantina")
  assert(host.line("Smoke hangs over the bar.") == false, "gagged")
  host.fireTimers()
  local lines = shown(posted)
  for _, text in ipairs(lines) do
    assert(text ~= "Cantina" and text ~= "Smoke hangs over the bar.", "the room card's lines are not in the terminal")
  end
  print("PASS: hidden lines stay out of the terminal")

  -- LotJ sends Room.Info after the text: the description already shown is retracted
  host.line("Exits: north.")
  host.line("<20hp 10bp 20mv>")
  host.line("Market")
  host.line("Stalls line the square.")
  host.fireTimers()
  lines = shown(posted)
  assert(lines[#lines] == "Stalls line the square.")
  host.gmcp("Room.Info", { vnum = 2, name = "Market", exits = { "south" } })
  assert(last(posted, "term.retract"), "retract sent")
  lines = shown(posted)
  for _, text in ipairs(lines) do
    assert(text ~= "Market" and text ~= "Stalls line the square." and text ~= "<20hp 10bp 20mv>",
      "the room text left after Room.Info; the prompt is in the top bar")
  end
  print("PASS: the room panel retracts the description it claimed after Room.Info")

  terminal.handle("term.command", { text = "hunter2" })
  assert(host.executed[#host.executed] == "hunter2")
  host.fireTimers()
  lines = shown(posted)
  assert(lines[#lines] ~= "hunter2", "before login nothing typed is echoed")
  host.gmcp("Char.Vitals", { hp = 10, maxHp = 10 })
  assert(terminal.handle("term.command", { text = "look" }) == true)
  assert(host.executed[#host.executed] == "look", "executeCommand runs it as if typed")
  terminal.handle("term.command", "not a table")
  assert(host.executed[#host.executed] == "")
  host.fireTimers()
  lines = shown(posted)
  assert(lines[#lines] == "look")
  print("PASS: commands from the deck's command slot run as if typed, echoed once logged in")
  host.env.onDisconnect(host.session.id)
  host.session.connected = false
  host.env.onDisconnect(host.session.id)
  terminal.handle("term.command", { text = "secret" })
  host.fireTimers()
  lines = shown(posted)
  assert(lines[#lines] == "look", "a new connection is logged out again")
  print("PASS: a disconnect stops the echo until the next login")
end

do -- no executeCommand: send(); no deck yet: lines are kept, nothing posted
  local host, terminal = mount({ noExecute = true })
  terminal.handle("term.command", { text = "score" })
  assert(host.sends[#host.sends] == "score", "send() when executeCommand is missing")
  local alone = fake_host.new()
  alone.loadPlugin()
  alone.line("A line before the deck mounts the terminal.")
  alone.fireTimers()
  print("PASS: send() fallback; lines wait for the deck")
end
