-- Guided tutorial (ONB-01) for players who have never played a MUD. Pure: the
-- steps are data and every transition returns a new progress table.
-- Flow from upstream lotj-mudlet-ui src/scripts/setup/tutorial.lua: a welcome
-- step, Previous/Next, End Tutorial at any step, a farewell, a saved "ran"
-- flag and a command to run it again. The text here is our own; every command
-- a step sends or prefills is a syntax line of the game's help
-- (docs/reference/lotj-commands.json; tests/acceptance/onb_01_spec.lua checks it).
--
-- Action kinds:
--   send    = sends `command` (a help syntax line with no placeholder)
--   prefill = puts `command` in the command line for the player to finish
--   holocron = opens the Holocron on `topic`
--   open    = opens a plugin window (`target`: console, datapad, holocron)

local STEPS = {
  { id = "welcome", title = "WELCOME TO LEGENDS OF THE JEDI",
    body = "A MUD is a text game: the game describes the place and you answer by typing commands. "
      .. "This guide shows the basics in a few steps. Skip it whenever you like; lotj-tutorial brings it back.",
    actions = {} },
  { id = "look", title = "LOOK AROUND",
    body = "Everything happens on the command line, under the main window. "
      .. "LOOK describes the room; EXITS lists the ways out.",
    actions = {
      { kind = "send", label = "LOOK", command = "look", topic = "LOOK", syntax = "look" },
      { kind = "send", label = "EXITS", command = "exits", topic = "EXITS", syntax = "exits" },
    } },
  { id = "move", title = "WALK THE WORLD",
    body = "To walk, type the direction: north, south, east, west, up, down, or just the letter (n, s, e, w). "
      .. "Use an exit that LOOK or EXITS showed.",
    actions = {
      { kind = "prefill", label = "DIRECTION", command = "north", topic = "NORTH", syntax = "north or n" },
      { kind = "holocron", label = "HELP: MOVING", topic = "NORTH" },
    } },
  { id = "self", title = "MEET YOUR CHARACTER",
    body = "SCORE shows your sheet; INVENTORY what you carry; EQUIPMENT what you wear. "
      .. "Health, movement and the Force also show on the status bar.",
    actions = {
      { kind = "send", label = "SCORE", command = "score", topic = "SCORE", syntax = "score" },
      { kind = "send", label = "INVENTORY", command = "inventory", topic = "INVENTORY", syntax = "inventory" },
      { kind = "send", label = "EQUIPMENT", command = "equipment", topic = "EQUIPMENT", syntax = "equipment" },
    } },
  { id = "talk", title = "TALK TO PEOPLE",
    body = "SAY talks to everyone in the room. Newcomer questions go on the NEWBIECHAT channel: "
      .. "experienced players usually answer. The Comms Hub gathers the channels in one window.",
    actions = {
      { kind = "prefill", label = "SAY", command = "say ", topic = "SAY", syntax = "say <message>" },
      { kind = "prefill", label = "NEWBIECHAT", command = "newbiechat ", topic = "NEWBIECHAT", syntax = "newbiechat <message>" },
    } },
  { id = "help", title = "ASK FOR HELP",
    body = "HELP <subject> opens the game's help. The Holocron sorts every topic by category "
      .. "and links to the official page.",
    actions = {
      { kind = "prefill", label = "HELP", command = "help ", topic = "HELP", syntax = "help <topic>" },
      { kind = "holocron", label = "HOLOCRON: NEWBIES", topic = "NEWBIE" },
    } },
  { id = "plugin", title = "THE PLUGIN'S WINDOWS",
    body = "The station console has a key for every help command, with a guided form. "
      .. "The Datapad keeps and sends files. Use [_] to dock a window and OFF to close it.",
    actions = {
      { kind = "open", label = "CONSOLE", target = "console" },
      { kind = "open", label = "DATAPAD", target = "datapad" },
      { kind = "open", label = "HOLOCRON", target = "holocron" },
    } },
  { id = "farewell", title = "READY FOR THE GALAXY",
    body = "Read the rules before you set out. If you get lost, ask on NEWBIECHAT. "
      .. "To see this guide again, type lotj-tutorial.",
    actions = {
      { kind = "holocron", label = "RULES", topic = "RULES" },
    } },
}

local TOTAL = #STEPS

local function clamp(step)
  step = math.floor(tonumber(step) or 1)
  if step < 1 then return 1 end
  if step > TOTAL then return TOTAL end
  return step
end

-- Saved progress (any table, maybe from an older version) -> clean progress.
local function normalize(saved)
  saved = type(saved) == "table" and saved or {}
  local tried = {}
  if type(saved.tried) == "table" then
    for key, value in pairs(saved.tried) do
      if type(key) == "string" and value == true then tried[key] = true end
    end
  end
  local status = saved.status
  if status ~= "active" and status ~= "skipped" and status ~= "done" then status = "new" end
  return { step = clamp(saved.step), status = status, tried = tried }
end

local function with(progress, changes)
  local copy = { step = progress.step, status = progress.status, tried = {} }
  for key, value in pairs(progress.tried) do copy.tried[key] = value end
  for key, value in pairs(changes) do copy[key] = value end
  return copy
end

local function go(progress, step)
  return with(progress, { step = clamp(step), status = "active" })
end

local function move(progress, delta)
  return go(progress, progress.step + delta)
end

local function skip(progress)
  return with(progress, { status = "skipped" })
end

local function finish(progress)
  return with(progress, { status = "done", step = TOTAL })
end

-- Restart from the welcome step; what was tried stays ticked.
local function restart(progress)
  return with(progress, { step = 1, status = "active" })
end

local function action(progress, index)
  local step = STEPS[progress.step]
  return step.actions[tonumber(index) or 0]
end

-- Tick an action as tried: "look:1".
local function mark(progress, index)
  local picked = action(progress, index)
  if not picked then return progress end
  local copy = with(progress, {})
  copy.tried[STEPS[progress.step].id .. ":" .. index] = true
  return copy
end

-- Plain table for the view.
local function view(progress)
  local step = STEPS[progress.step]
  local actions = {}
  for index, item in ipairs(step.actions) do
    actions[index] = { label = item.label, kind = item.kind, tried = progress.tried[step.id .. ":" .. index] == true }
  end
  return {
    index = progress.step, total = TOTAL, id = step.id, title = step.title, body = step.body,
    first = progress.step == 1, last = progress.step == TOTAL, status = progress.status, actions = actions,
  }
end

-- First load in a world: show it. Closed mid-way: show it again where it was.
local function autoOpen(progress)
  return progress.status == "new" or progress.status == "active"
end

return {
  STEPS = STEPS, normalize = normalize, go = go, move = move, skip = skip, finish = finish,
  restart = restart, action = action, mark = mark, view = view, autoOpen = autoOpen,
}
