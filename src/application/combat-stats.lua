-- Combat statistics use case (HUD-03). Ports: classify(line) -> event (the
-- combat-line domain), publish(view) for the Stats tab. Commands follow the
-- upstream combatstats aliases (print, clear, help); there is no echo to mute.

local HELP = {
  "combatstats - average damage, accuracy and dodge rate of a fight (from combatstats.mpackage).",
  "combatstats print - show the collected data (also the Stats tab of the comms hub).",
  "combatstats clear - clear the collected data.",
  "combatstats help - show this help.",
}

local function new(deps)
  local rules, classify, publish = deps.rules, deps.classify, deps.publish
  local state = rules.empty()

  -- Publish only when a shown number changes (an HP baseline or healing changes none).
  local function changed(next)
    local before = rules.view(state)
    state = next
    local after = rules.view(state)
    for key, value in pairs(after) do
      if before[key] ~= value then return publish(after) end
    end
  end

  local app = {}

  function app.readLine(line)
    local event = classify(line)
    if event then changed(rules.record(state, event)) end
  end

  function app.observeVitals(data)
    if type(data) == "table" then changed(rules.vitals(state, data.hp)) end
  end

  function app.disconnected() state = rules.forget(state) end

  function app.view() return rules.view(state) end

  -- say(key, default, vars): the text in the player's language (t, I18N-02), else the English here.
  local function say(key, default, vars)
    if deps.t then return deps.t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end
  function app.command(args)
    local word = (args or ""):match("^%s*(%S*)")
    if word == "" or word == "print" then return rules.lines(rules.view(state), deps.t) end
    if word == "clear" then
      state = rules.empty()
      publish(rules.view(state))
      return { say("combat.cleared", "Combatstats cleared") }
    end
    if word == "help" then
      if not deps.t then return HELP end
      local lines = {}
      for i, line in ipairs(HELP) do lines[i] = say("combat.help." .. i, line) end
      return lines
    end
    return { say("combat.unknown", "unknown option: %{word} (see combatstats help)", { word = word }) }
  end

  return app
end

return { new = new }
