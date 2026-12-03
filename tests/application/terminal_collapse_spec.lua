-- DECK-28: key and button commands that get no answer share one RP LOG line;
-- the setting ui_responses (noisy) shows every key command's answer instead,
-- the lines the deck keeps off the RP LOG included (src/application/terminal.lua).
local rules = dofile("src/domain/terminal-buffer.lua")
local outcome = dofile("src/domain/command-outcome.lua")
local application = dofile("src/application/terminal.lua")

local PROMPT = "<100hp 100mv>"
local function make(opts)
  opts = opts or {}
  local published, timers = {}, {}
  local app = application.new({
    rules = rules, outcome = outcome, verbose = opts.verbose, t = opts.t,
    isPrompt = function(line) return line == PROMPT end,
    publish = function(message) published[#published + 1] = message end,
    schedule = function(ms, fn) timers[#timers + 1] = { ms = ms, fn = fn }; return true end,
    run = function() end,
  })
  local function fire()
    local list = timers
    timers = {}
    for _, timer in ipairs(list) do if timer.ms == 40 then timer.fn() else timers[#timers + 1] = timer end end
  end
  local function key(command, answer, shown)
    app.submit(command, "ui")
    fire()
    for _, text in ipairs(answer or {}) do
      app.heard(text)
      if shown then app.line(text, nil, text) end
    end
    app.heard(PROMPT)
    app.line(PROMPT, nil, PROMPT)
    fire()
  end
  local function shown()
    app.ready()
    local out = {}
    for _, entry in ipairs(published[#published].lines) do
      if entry.text ~= PROMPT then out[#out + 1] = (entry.kind or "line") .. ":" .. entry.text end
    end
    return table.concat(out, "|")
  end
  return app, published, key, shown, fire
end

do -- silent key commands next to each other: one line
  local app, published, key, shown = make()
  key("north")
  key("north")
  key("east")
  assert(shown() == "echo:north · north · east", shown())
  local updates = {}
  for _, message in ipairs(published) do if message.event == "echo" then updates[#updates + 1] = message.text end end
  assert(#updates == 2 and updates[2] == "north · north · east", "the page's line grows")
  local retracted = 0
  for _, message in ipairs(published) do if message.event == "retract" then retracted = retracted + 1 end end
  assert(retracted == 2, "the merged echoes leave the page")
  print("PASS: silent key commands collapse into one line")
end

do -- an answer, a game line, a typed command or a failure starts a new line
  local app, _, key, shown, fire = make()
  key("north")
  key("look", { "A dusty street." }, true)
  key("north")
  app.line("Bob arrives.", nil, "Bob arrives.")
  key("north")
  app.submit("save")
  fire()
  app.heard(PROMPT)
  key("north")
  key("west", { "Alas, you cannot go that way." }, true)
  key("west")
  assert(shown() == "echo:north|echo:look|line:A dusty street.|echo:north|line:Bob arrives.|echo:north|echo:save|echo:north|echo:west|line:Alas, you cannot go that way.|echo:west", shown())
  print("PASS: anything in between keeps the lines apart")
end

do -- an answer kept off the RP LOG still counts as an answer: no collapse
  local _, _, key, shown = make()
  key("inventory", { "You are carrying:" }, false)
  key("inventory", { "You are carrying:" }, false)
  assert(shown() == "echo:inventory|echo:inventory")
  print("PASS: hidden answers do not collapse")
end

do -- the echo still in the batch grows without a page message
  local app, published, _, shown, fire = make()
  app.submit("north", "ui")
  app.heard(PROMPT)
  app.submit("south", "ui")
  app.heard(PROMPT)
  fire()
  assert(shown() == "echo:north · south")
  for _, message in ipairs(published) do assert(message.event ~= "echo" and message.event ~= "retract") end
  print("PASS: a merge before the batch leaves sends one line")
end

do -- ui_responses: every key command's hidden answer, or that none came, as a note; nothing collapses
  local verbose = true
  local _, _, key, shown = make({ verbose = function() return verbose end,
    t = function(k, vars, default) return k .. (vars and ("=" .. vars.answer) or "") .. "/" .. default end })
  key("north")
  key("north")
  key("inventory", { "You are carrying:", "a comlink" }, false)
  key("look", { "A dusty street.", "Exits: north." }, true)
  assert(shown() == table.concat({ "echo:north", "note:term.ui.none/↳ no answer from the game",
    "echo:north", "note:term.ui.none/↳ no answer from the game",
    "echo:inventory", "note:term.ui.hidden=You are carrying:\na comlink/↳ You are carrying:\na comlink",
    "echo:look", "line:A dusty street.", "line:Exits: north.", "note:term.ui.none/↳ no answer from the game" }, "|"), shown())
  verbose = false
  key("north")
  key("north")
  local tail = shown()
  assert(tail:find("|echo:north · north$"), tail)
  print("PASS: ui_responses shows each key command's answer")
end

do -- typed commands never collapse; without t the English words show
  local app, _, key, shown, fire = make({ verbose = function() return true end })
  app.submit("north")
  fire()
  app.heard(PROMPT)
  app.submit("north")
  fire()
  app.heard(PROMPT)
  key("east")
  assert(shown() == "echo:north|echo:north|echo:east|note:↳ no answer from the game", shown())
  print("PASS: typed commands keep their own lines")
end
