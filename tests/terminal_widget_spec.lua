-- Own terminal wiring through the fake host: game lines with their colours
-- reach lotj-terminal, hidden lines never do, the room panel retracts the
-- description it claims after Room.Info, typed commands run as if typed, and
-- the TERM key swaps our terminal and MudForge's.
local fake_host = dofile("tests/support/fake_host.lua")
local T = "lotj-terminal"

local function hidden(host, id)
  local last
  for _, call in ipairs(host.calls) do
    if (call[1] == "hideWidget" or call[1] == "showWidget") and call[2] == id then last = call[1] end
  end
  return last == "hideWidget"
end

local function shownLines(host)
  local lines, order = {}, {}
  for _, message in ipairs(host.messages[T] or {}) do
    if message.event == "reset" then lines, order = {}, {} end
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

do -- on by default: ours is open, MudForge's terminal hidden
  local host = fake_host.new()
  host.loadPlugin()
  assert(host.widgets[T] and host.widgets[T].visible == true, "our terminal is on screen")
  assert(hidden(host, "terminal"), "MudForge's terminal is hidden")
  assert(host.widgets[T].properties.content:find('id="term-input"', 1, true))

  host.post(T, "ready", {})
  assert(host.last(T, "reset").secret == false)
  -- the fake host has no timers to wait for: addTimer runs nothing, fireTimers flushes
  host.env.onLine(host.session.id, "\27[1;32mGreen\27[0m", "Green")
  host.fireTimers()
  local batch = host.last(T, "lines")
  assert(batch.lines[1].text == "\27[1;32mGreen\27[0m", "the raw line with its colours")
  print("PASS: game lines reach our terminal with their colours")

  -- a line a subscriber keeps off the terminal never reaches ours
  host.gmcp("Room.Info", { vnum = 1, name = "Cantina", exits = { "north" } })
  host.post("lotj-room-panel", "ready", {})
  host.line("Cantina")
  assert(host.line("Smoke hangs over the bar.") == false, "gagged")
  host.fireTimers()
  local lines = shownLines(host)
  assert(lines[#lines] == "Cantina", "the gagged description is not in our terminal")
  print("PASS: hidden lines stay out of our terminal")

  -- LotJ sends Room.Info after the text: the description already shown is retracted
  host.line("Exits: north.")
  host.line("<20hp 10bp 20mv>")
  host.line("Market")
  host.line("Stalls line the square.")
  host.fireTimers()
  lines = shownLines(host)
  assert(lines[#lines] == "Stalls line the square.")
  host.gmcp("Room.Info", { vnum = 2, name = "Market", exits = { "south" } })
  assert(host.last(T, "retract"), "retract sent")
  lines = shownLines(host)
  assert(lines[#lines] == "Market", "the description left our terminal; the name stays")
  print("PASS: the room panel retracts the description it claimed after Room.Info")

  -- typed commands run through the command processor and are echoed
  host.post(T, "command", { text = "look" })
  assert(host.executed[#host.executed] == "look", "executeCommand runs it as if typed")
  host.post(T, "command", {})
  assert(host.executed[#host.executed] == "")
  host.fireTimers()
  lines = shownLines(host)
  assert(lines[#lines] == "look")
  -- panel buttons hand the focus to our input
  host.post("lotj-room-panel", "move", { dir = "south" })
  assert(host.last(T, "focus") and host.last(T, "focus").text == nil)
  print("PASS: typed commands run as if typed; focus comes back to our input")

  -- TERM toggles our terminal and MudForge's, and remembers it
  host.post("lotj-launcher", "open", { id = "term" })
  assert(host.widgets[T].visible == false and not hidden(host, "terminal"))
  assert(host.tables["lotj-settings"].own_terminal == false)
  host.post("lotj-room-panel", "move", { dir = "north" })
  assert(host.count("focusPrompt") > 0, "MudForge's prompt gets the focus while ours is off")
  host.post("lotj-launcher", "open", { id = "term" })
  assert(host.widgets[T].visible == true and hidden(host, "terminal"))
  print("PASS: TERM swaps our terminal and MudForge's")
end

do -- saved off: MudForge's terminal stays; no executeCommand: send()
  local host = fake_host.new({ tables = { ["lotj-settings"] = { own_terminal = false } }, noExecute = true })
  host.loadPlugin()
  assert(host.widgets[T].visible == false and not hidden(host, "terminal"))
  host.post(T, "command", { text = "score" })
  assert(host.sends[#host.sends] == "score", "send() when executeCommand is missing")
  print("PASS: own_terminal off keeps MudForge's terminal")
end

do -- no widget: MudForge's terminal stays and no TERM key
  local host = fake_host.new({ failWidget = { [T] = true } })
  host.loadPlugin()
  assert(not hidden(host, "terminal"))
  assert(not host.widgets["lotj-launcher"].properties.content:find('data-open="term"', 1, true))
  host.line("A line with no terminal to show it.")
  host.commands["lotj-set"]("own_terminal off")
  print("PASS: without our widget MudForge's terminal stays")
end
