-- ONB-01 acceptance: a guided tutorial for players who have never played a
-- MUD. Interactive steps; it can be skipped and resumed; progress is saved per
-- world in the `lotj-tutorial` table.
-- Still to check in MudForge: the window opens on first load, buttons work and
-- progress survives a reload.
local fake_host = dofile("tests/support/fake_host.lua")
local tutorial = dofile("src/domain/tutorial.lua")
local W = "lotj-tutorial"

-- Every command a step sends or prefills is a help syntax line.
local function read(path)
  local file = assert(io.open(path, "rb"))
  local text = file:read("*a")
  file:close()
  return text
end
local reference = read("docs/reference/lotj-commands.json")
local function syntaxLines(keyword)
  local at = assert(reference:find('"keywords": %[[^%]]-"' .. keyword .. '"'), "help keyword " .. keyword)
  local block = reference:match('"syntax": %[(.-)%]', at)
  local lines = {}
  for line in block:gmatch('"(.-)"') do lines[line] = true end
  return lines
end
for _, step in ipairs(tutorial.STEPS) do
  for _, action in ipairs(step.actions) do
    if action.kind == "send" or action.kind == "prefill" then
      assert(syntaxLines(action.topic)[action.syntax], step.id .. ": " .. action.syntax .. " is not in HELP " .. action.topic)
      local head = action.syntax:match("^(%S+)")
      assert(action.command:match("^(%S+)") == head, step.id .. ": " .. action.command .. " follows " .. action.syntax)
      if action.kind == "send" then assert(not action.syntax:find("<", 1, true), "send has no placeholder") end
    end
  end
end
print("PASS: ONB-01 every tutorial command is a help syntax line")

-- First load in a world: the tutorial stays closed until the player opens it
-- (launcher GUIA key or `lotj-tutorial`), then starts on the welcome step.
local host = fake_host.new()
host.loadPlugin()
local window = assert(host.widgets[W], "the tutorial window exists")
assert(window.visible == false, "the tutorial never opens by itself")
host.commands["lotj-tutorial"]()
assert(window.visible == true, "lotj-tutorial opens it")
host.post(W, "ready", {})
local step = host.last(W, "step").step
assert(step.index == 1 and step.first and step.total == #tutorial.STEPS)

-- Interactive steps: buttons send, prefill and open windows.
host.post(W, "next", {})
step = host.last(W, "step").step
assert(step.id == "look" and step.actions[1].label == "LOOK")
host.post(W, "act", { index = 1 })
assert(host.sends[#host.sends] == "look", "LOOK sends look")
assert(host.last(W, "step").step.actions[1].tried == true, "a tried action is ticked")
host.post(W, "next", {})
host.post(W, "act", { index = 1 })
local prefilled
-- The deck is on: its CMD line is the command line the player sees.
for _, m in ipairs(host.messages["lotj-deck"] or {}) do
  if m.event == "prefill" and m.text == "north" then prefilled = true end
end
assert(prefilled, "DIRECTION prefills the command line")
host.post(W, "act", { index = 2 })
assert(host.widgets["lotj-holocron"].visible == true, "the help button opens the Holocron")
assert(host.last("lotj-holocron", "topic").detail.topic:find("^NORTH"), "on the movement topic")
assert(host.tables["lotj-tutorial"].step == 3 and host.tables["lotj-tutorial"].status == "active", "progress is saved")

-- Skip: hidden and remembered; a new load in this world does not show it.
host.post(W, "skip", {})
assert(window.visible == false and host.tables["lotj-tutorial"].status == "skipped")
local again = fake_host.new({ tables = { ["lotj-tutorial"] = host.tables["lotj-tutorial"] } })
again.loadPlugin()
assert(again.widgets[W].visible == false, "a skipped tutorial stays closed on the next load")

-- Resume: lotj-tutorial opens it where it stopped.
again.commands["lotj-tutorial"]()
assert(again.widgets[W].visible == true)
again.post(W, "ready", {})
assert(again.last(W, "step").step.index == 3, "resumes on the saved step")
assert(again.last(W, "step").step.actions[1].tried == true, "what was tried stays ticked")

-- Finish on the last step; restart from the welcome step.
for _ = 1, #tutorial.STEPS do again.post(W, "next", {}) end
assert(again.last(W, "step").step.last == true)
again.post(W, "finish", {})
assert(again.widgets[W].visible == false and again.tables["lotj-tutorial"].status == "done")
again.commands["lotj-tutorial"]("restart")
assert(again.widgets[W].visible == true and again.last(W, "step").step.index == 1, "restart opens the welcome step")
print("PASS: ONB-01 interactive steps, skip, resume, finish and restart")
