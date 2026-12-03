-- AUTO panel use case: the bot loops (src/application/bot.lua) and the
-- plugin switches (src/domain/settings.lua) as keys, so a new player runs
-- them without typing; every key carries a tooltip for the deeper detail.
-- STUDY and LOOP need an object or a command, so they prefill the command bar.
-- ports: bot { start(args), stop(), continue(), state() -> { kind, paused, step } | nil },
-- settings { get(key), set(key, value) }, list (settings rules list),
-- prefill(text), publish(view); t(key, vars, default) (I18N-02, optional): names
-- and tips by key (auto.loop.<id>, auto.setup.<id>, setting.<key>, each with
-- .tip), the English here as default.

local LOOPS = {
  { id = "research", label = "RESEARCH", start = "research",
    tip = "Reads your skill list and researches each skill under 90%, one after another, in a library." },
  { id = "ponder", label = "PONDER", start = "ponder", tip = "Ponders again after every attempt." },
  { id = "study", label = "STUDY ▸", prefill = "lotj-bot study ",
    tip = "Studies an object again after every attempt: type the object, then Enter." },
  { id = "build", label = "BUILD ▸", prefill = "lotj-bot build ",
    tip = "Builds ship frames with buildship, cycling hull, circuits, weapons and engines; separate frames with commas. Pauses when a component runs out." },
  { id = "custom", label = "LOOP ▸", prefill = "lotj-bot loop ",
    tip = "Repeats a botting skill each time the game says it is done: <command> = <done line>." },
}
-- GAME SETUP: keys that prefill a game setting for the player to send.
local SETUP = {
  { id = "prompt", label = "DECK PROMPT ▸",
    tip = "Puts a game prompt in the command bar that shows tone, time of day, ambience and OOC points on the top bar. Press Enter to use it; `prompt default` brings LotJ's back." },
}

local function new(ports)
  local open = false
  local api = {}
  local function tr(key, default, vars) return ports.t and ports.t(key, vars, default) or default end

  local function status()
    local run = ports.bot.state()
    if not run then return false, tr("auto.idle", "idle") end
    local text = run.kind .. (run.paused and " " .. tr("auto.paused", "(paused)") or "")
    if run.step then text = text .. ": " .. run.step end
    return true, text
  end

  local shown -- the bot status last published
  local function view()
    local running, text = status()
    shown = text
    local loops, settings = {}, {}
    for _, loop in ipairs(LOOPS) do loops[#loops + 1] = { id = loop.id, label = tr("auto.loop." .. loop.id, loop.label),
      tip = tr("auto.loop." .. loop.id .. ".tip", loop.tip) } end
    for _, item in ipairs(ports.list) do
      settings[#settings + 1] = { key = item.key, name = tr("setting." .. item.key, item.name or item.key),
        tip = tr("setting." .. item.key .. ".tip", item.tip or item.label),
        on = ports.settings.get(item.key) == true }
    end
    local setup = {}
    for _, key in ipairs(SETUP) do setup[#setup + 1] = { id = key.id, label = tr("auto.setup." .. key.id, key.label),
      tip = tr("auto.setup." .. key.id .. ".tip", key.tip) } end
    return { open = open, bot = { running = running, status = text }, loops = loops, settings = settings, setup = setup }
  end
  local function publish() ports.publish(view()) end

  function api.open() open = true; publish(); return true end
  function api.close() open = false; publish() end
  api.refresh = publish
  -- poll(): after a game line, publish only when the panel is open and the bot status moved.
  function api.poll()
    if not open then return false end
    local _, text = status()
    if text == shown then return false end
    publish()
    return true
  end

  local function known(key)
    for _, item in ipairs(ports.list) do if item.key == key then return true end end
    return false
  end

  -- op(kind, a): "open" | "close" | "loop" id | "stop" | "continue" | "toggle" key.
  function api.op(kind, a)
    local done = false
    if kind == "open" then return api.open() end
    if kind == "close" then api.close(); return true end
    if kind == "loop" then
      for _, loop in ipairs(LOOPS) do
        if loop.id == a then
          if loop.prefill then ports.prefill(loop.prefill); done = true
          else done = ports.bot.start(loop.start) == true end
        end
      end
    elseif kind == "setup" and a == "prompt" and ports.prompt then
      ports.prefill(ports.prompt); done = true
    elseif kind == "stop" then done = ports.bot.stop() == true
    elseif kind == "continue" then done = ports.bot.continue() == true
    elseif kind == "toggle" and known(a) then
      done = ports.settings.set(a, not ports.settings.get(a)) == true
    else
      return false
    end
    publish()
    return done
  end

  api.view = view
  return api
end

return { new = new, LOOPS = LOOPS, SETUP = SETUP }
