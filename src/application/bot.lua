-- Bot use case (UTIL-01 autoresearch, UTIL-02 study/ponder, and the other
-- skills HELP BOTTING allows): one loop at a time, under the game's own
-- `bot` command, which every start sends first.
--   research            reads `practice`, then researches each skill under
--                       90% (research first), moving on when books can't help
--   study <object>      studies the object again after each attempt
--   ponder              ponders again after each attempt
--   loop <cmd> = <text> repeats an allowed command each time <text> arrives
--   build <ship>[, ...] buildship on each frame in turn, cycling hull,
--                       circuits, weapons and engines (UTIL-06); a missing
--                       component pauses it (no take/drop under the bot flag)
-- "Botting time limit reached." pauses the loop; "You may now bot again."
-- sends `bot start` and resumes it, first `afk` when the cooldown left the
-- character AFK (UTIL-03, upstream bot_resume). An interrupted study waits
-- for `continue`.
-- ports: rules (src/domain/bot.lua), send(command) -> boolean, report(text);
-- t(key, vars, default) (I18N-02, optional): the reports by bot.* key.

local function new(ports)
  local rules = ports.rules
  local run, collecting = nil, nil
  local afk = false -- tracked with or without a loop (the cooldown sets it)
  local api = {}

  local function report(text) ports.report(text) end
  -- say(key, default, vars): the text in the player's language (ports.t, I18N-02), else the English here.
  local function say(key, default, vars)
    if ports.t then return ports.t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end

  -- current(): the command the loop repeats now.
  local function current()
    if run.kind == "research" then return run.queue[run.index] and ("research " .. run.queue[run.index]) or nil end
    if run.kind == "build" then return "buildship '" .. run.ships[1] .. "' " .. run.part end
    return run.command
  end

  local function fire()
    local command = current()
    if not command then
      report(say("bot.research.done", "research: nothing left under 90%; the loop ends"))
      run = nil
      return false
    end
    if run.kind == "research" then
      report(say("bot.research.step", "research %{index}/%{total}: %{skill}",
        { index = run.index, total = #run.queue, skill = run.queue[run.index] }))
    end
    return ports.send(command) == true
  end

  local function begin(newRun)
    run, collecting = newRun, nil
    if not ports.send("bot start") then run = nil; report(say("bot.offline", "offline: nothing started")); return false end
    if run.kind == "research" then
      collecting = {}
      report(say("bot.research.reading", "research: reading the practice list"))
      return ports.send("practice") == true
    end
    report(say("bot.started", "%{kind}: %{step} (bot start sent; lotj-bot stop ends it)", { kind = run.kind, step = current() }))
    return fire()
  end

  -- start(words): "research" | "study <object>" | "ponder" | "build <ship>[, ...]" | "loop <command> = <text>".
  function api.start(words)
    words = type(words) == "string" and words or ""
    local kind, rest = words:match("^%s*(%S*)%s*(.-)%s*$")
    kind = kind:lower()
    if kind == "research" then return begin({ kind = "research", queue = {}, index = 1 }) end
    if kind == "ponder" then return begin({ kind = "ponder", command = "ponder" }) end
    if kind == "study" and rest ~= "" then return begin({ kind = "study", command = "study " .. rest }) end
    if kind == "build" then
      local ships = {}
      for name in rest:gmatch("[^,]+") do ships[#ships + 1] = name:match("^%s*(.-)%s*$") end
      for i = #ships, 1, -1 do if ships[i] == "" then table.remove(ships, i) end end
      if #ships > 0 then return begin({ kind = "build", ships = ships, part = "hull" }) end
      report(say("bot.build.usage", "build: lotj-bot build <ship frame>[, <ship frame>...]"))
      return false
    end
    if kind == "loop" then
      local command, done = rest:match("^(.-)%s*=%s*(.-)$")
      if command and command ~= "" and done ~= "" and rules.allowed(command) then
        return begin({ kind = "loop", command = command, done = done })
      end
      report(say("bot.loop.usage", "loop: lotj-bot loop <command> = <line the game sends when it is done>; only %{list}",
        { list = "buildship, decrypt_file, develop, encrypt_file, makearmor, ponder, research, secure, slice, study" }))
      return false
    end
    report(say("bot.usage", "use: lotj-bot research | study <object> | ponder | build <ship>[, ...] | loop <command> = <done line> | continue | stop | status"))
    return false
  end

  function api.stop()
    if not run then report(say("bot.none", "no loop running")); return false end
    report(say("bot.stopped", "%{kind}: stopped; bot stop clears the game's bot flag", { kind = run.kind }))
    run, collecting = nil, nil
    ports.send("bot stop")
    return true
  end

  -- continue(): after an interruption or a pause, the current step again.
  function api.continue()
    if not run then report(say("bot.none", "no loop running")); return false end
    run.paused = false
    return fire()
  end

  function api.status()
    if not run then report(say("bot.none", "no loop running")); return nil end
    local text = run.kind .. (run.paused and " " .. say("auto.paused", "(paused)") or "") .. ": "
      .. (current() or say("bot.reading", "reading the practice list"))
    report(text)
    return text
  end

  -- line(text): one game line (clean).
  function api.line(text)
    local mood = rules.reading(nil, text)
    if mood == "afk" or mood == "notAfk" then afk = mood == "afk"; return end
    if not run or type(text) ~= "string" then return end
    if collecting then
      if text:match("^%-%-%-+Skills") then collecting.open = true end
      if collecting.open then collecting[#collecting + 1] = text end
      if text:match("^To see a shorter practice list") then
        run.queue, collecting = rules.researchQueue(collecting), nil
        report(say("bot.research.queue", "research: %{count} skills under 90%", { count = #run.queue }))
        fire()
      end
      return
    end
    local meaning = rules.reading(run.kind, text)
    if run.kind == "loop" and text:match("^%s*(.-)%s*$") == run.done then meaning = "again" end
    if meaning == "halt" then
      run.paused = true
      report(say("bot.halt", "%{kind}: bot time limit reached; paused until the game lets you bot again", { kind = run.kind }))
    elseif meaning == "resume" and run.paused then
      run.paused = false
      if afk then afk = not ports.send("afk") end
      if ports.send("bot start") then fire() end
    elseif meaning == "again" and not run.paused then
      fire()
    elseif meaning == "next" and not run.paused then
      run.index = run.index + 1
      fire()
    elseif meaning == "nextPart" and not run.paused then
      run.part = rules.nextPart(run.part)
      fire()
    elseif meaning == "noComponent" then
      run.paused = true
      report(say("bot.build.noComponent", "build: no %{part} component in hand; take some, then lotj-bot continue", { part = run.part }))
    elseif meaning == "shipDone" then
      table.remove(run.ships, 1)
      if #run.ships > 0 then return fire() end
      report(say("bot.build.done", "build: every ship in the queue is done; bot stop sent"))
      run = nil
      ports.send("bot stop")
    elseif meaning == "interrupted" then
      run.paused = true
      report(say("bot.interrupted", "%{kind}: interrupted; lotj-bot continue picks up where it stopped", { kind = run.kind }))
    end
  end

  function api.running() return run ~= nil end
  -- afk(): the game said the character is AFK (and has not said otherwise since).
  function api.afk() return afk end
  -- state(): { kind, paused, step } of the loop, or nil (the deck's AUTO panel).
  function api.state()
    if not run then return nil end
    return { kind = run.kind, paused = run.paused == true, step = current() }
  end

  return api
end

return { new = new }
