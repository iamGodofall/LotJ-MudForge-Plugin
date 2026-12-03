-- Tutorial use case (ONB-01): walks the steps, runs a step's buttons and saves
-- progress after every change.
-- Ports:
--   rules   = src/domain/tutorial.lua
--   load() -> saved progress table or nil (per world)
--   save(progress) -> stores it (per world)
--   send(command) -> true when the game received it, false when offline
--   prefill(text) -> puts text in the command line
--   holocron(topic) -> opens the Holocron on a topic
--   open(target) -> opens a plugin window ("console", "datapad", "holocron")
--   show(), hide() -> the tutorial window
--   publish(message) -> tells the view what happened ({ event = ... })
--   t(key, vars, default) -> text in the interface language (I18N-02;
--     optional): the step's title, body and button labels, keyed
--     tutorial.<step id>.title / .body / .<action index>, English by default.

local function new(ports)
  local rules = ports.rules
  local t = ports.t or function(_, _, default) return default end
  local progress = rules.normalize(ports.load())

  local function publish(message)
    local step = message.step
    if step then
      local prefix = "tutorial." .. step.id .. "."
      step.title = t(prefix .. "title", nil, step.title)
      step.body = t(prefix .. "body", nil, step.body)
      for index, action in ipairs(step.actions) do action.label = t(prefix .. index, nil, action.label) end
    end
    ports.publish(message)
  end

  local function commit(nextProgress)
    progress = nextProgress
    ports.save(progress)
    publish({ event = "step", step = rules.view(progress) })
  end

  local function ready()
    publish({ event = "step", step = rules.view(progress) })
  end

  local function move(delta)
    commit(rules.move(progress, tonumber(delta) or 0))
  end

  local function skip()
    commit(rules.skip(progress))
    ports.hide()
  end

  local function finish()
    commit(rules.finish(progress))
    ports.hide()
  end

  local function act(index)
    local action = rules.action(progress, index)
    if not action then return false end
    if action.kind == "send" and not ports.send(action.command) then
      publish({ event = "offline", command = action.command })
      return false
    end
    if action.kind == "prefill" then
      ports.prefill(action.command)
    elseif action.kind == "holocron" then
      ports.holocron(action.topic)
    elseif action.kind == "open" then
      ports.open(action.target)
    end
    commit(rules.mark(progress, index))
    return true
  end

  -- `lotj-tutorial` resumes where it stopped; `lotj-tutorial restart` starts over.
  local function resume(args)
    local word = type(args) == "string" and args:match("^%s*(%S+)") or nil
    if word == "restart" then
      commit(rules.restart(progress))
    else
      commit(rules.go(progress, progress.step))
    end
    ports.show()
  end

  -- On load: show it the first time in a world, or again if it was left open.
  local function start()
    if not rules.autoOpen(progress) then return false end
    commit(rules.go(progress, progress.step))
    ports.show()
    return true
  end

  return {
    ready = ready, move = move, skip = skip, finish = finish, act = act, resume = resume, start = start,
    progress = function() return progress end,
  }
end

return { new = new }
