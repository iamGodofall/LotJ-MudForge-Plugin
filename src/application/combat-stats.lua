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

  function app.command(args)
    local word = (args or ""):match("^%s*(%S*)")
    if word == "" or word == "print" then return rules.lines(rules.view(state)) end
    if word == "clear" then
      state = rules.empty()
      publish(rules.view(state))
      return { "Combatstats cleared" }
    end
    if word == "help" then return HELP end
    return { "unknown option: " .. word .. " (see combatstats help)" }
  end

  return app
end

return { new = new }
