-- Autoflight use case (NAV-11): LotJCommunity Autoflight 2.0.
-- `lotj-fly <planet>` opens the ship's hatch, boards, launches, looks the
-- planet up (showplanet, kept off the RP LOG), calculates the jump to 500
-- units above it, jumps, sets course, lands on the chosen pad (the next one
-- when a pad is restricted) and walks out, closing and refuelling the ship.
-- Setup, saved per world: `lotj-fly ship <name>`, `enter <dirs>|none` (hatch
-- to cockpit), `exit <dirs>|none` (cockpit to hatch), `pad <n>`.
-- Flying is not a skill HELP BOTTING lets a client automate: this runs only
-- while the player is at the screen. It will not start, and it stops, while
-- the character is AFK or under the game's BOTTING flag.
-- ports: rules (src/domain/autoflight.lua), send(command) -> boolean,
-- report(text), present() -> boolean, schedule(ms, callback) -> cancel | nil,
-- load() -> config | nil, save(config); t(key, vars, default) (I18N-02,
-- optional): the reports by fly.* key.

local function new(ports)
  local rules = ports.rules
  local stored = ports.load()
  local config = type(stored) == "table" and stored or {}
  local run -- { planet, stage, pads, padIndex, system, x, y, z, looking, cancel }
  local landed = function() end
  local api = {}

  -- say(key, default, vars): the text in the player's language (ports.t, I18N-02), else the English here.
  local function say(key, default, vars)
    if ports.t then return ports.t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end
  local function report(text) ports.report(say("fly.line", "LOTJ fly · %{text}", { text = text })) end

  local function finish(why)
    if run and run.cancel then run.cancel() end
    run = nil
    if why then report(why) end
  end

  local function sendAll(commands)
    for _, command in ipairs(commands) do
      if not ports.send(command) then finish(say("fly.offline", "offline: stopped")); return false end
    end
    return true
  end

  local function later(ms, callback)
    if run.cancel then run.cancel() end
    run.cancel = ports.schedule(ms, function() if run then run.cancel = nil; callback() end end)
  end

  local function land()
    local pads = run.pads
    if #pads == 0 then return sendAll({ rules.land(run.planet) }) end
    if run.padIndex > #pads then run.padIndex = 1 end
    return sendAll({ rules.land(run.planet, pads[run.padIndex]) })
  end

  local handlers = {
    hatchOpen = function()
      if run.stage ~= "boarding" then return end
      run.stage = "flying"
      sendAll(rules.board(config))
    end,
    noShip = function() if run.stage == "boarding" then finish(say("fly.noShip", "no %{ship} here: check the ship and where you are", { ship = config.ship })) end end,
    badCode = function() if run.stage == "boarding" then finish(say("fly.badCode", "wrong hatch code: stopped")) end end,
    launched = function()
      run.stage, run.system, run.x, run.y, run.z = "lookup", nil, nil, nil, nil
      sendAll({ rules.showplanet(run.planet) })
    end,
    showStart = function() end,
    showEnd = function()
      if run.stage ~= "lookup" then return end
      run.stage = "jump"
      local calc = rules.calculate(run.system, run.x, run.y, run.z)
      if not calc then return finish(say("fly.noCoords", "showplanet gave no system or coordinates: calculate by hand")) end
      sendAll({ calc })
    end,
    system = function(data) if run.stage == "lookup" then run.system = data.system end end,
    coords = function(data) if run.stage == "lookup" then run.x, run.y, run.z = data.x, data.y, data.z end end,
    hyperReady = function() sendAll({ "hyper" }) end,
    hyperWait = function() later(rules.HYPER_RETRY_MS, function() sendAll({ "hyper" }) end) end,
    noFuel = function()
      sendAll({ "calc stop" })
      finish(say("fly.noFuel", "not enough fuel: fly closer, calculate by hand, then lotj-fly again"))
    end,
    outOfHyper = function() sendAll({ rules.course(run.planet) }) end,
    orbit = function()
      run.stage, run.pads, run.padIndex = "landing", {}, tonumber(config.pad) or 1
      sendAll({ rules.land(run.planet) })
      later(rules.PADS_MS, land)
    end,
    padsStart = function() run.pads = {} end,
    pad = function(data) if run.stage == "landing" then run.pads[#run.pads + 1] = data.pad end end,
    restricted = function()
      run.padIndex = run.padIndex + 1
      land()
    end,
    landed = function()
      local planet = run.planet
      sendAll(rules.disembark(config))
      finish(say("fly.landed", "landed on %{planet}", { planet = planet }))
      landed()
    end,
  }

  -- line(text) -> true when the line is part of the planet lookup (hide it).
  function api.line(text)
    if not run then return false end
    local event, data = rules.classify(text)
    if event == "showStart" and run.stage == "lookup" then run.looking = true end
    local hide = run.looking == true
    if event == "showEnd" then run.looking = nil end
    if not event then return hide end
    if not ports.present() then finish(say("fly.afk", "stopped: AFK or botting (flying is not a bot skill)")); return hide end
    handlers[event](data)
    return hide
  end

  local function ready()
    if not config.ship then return say("fly.need.ship", "no ship: lotj-fly ship <name>") end
    if not config.enter then return say("fly.need.enter", "no way in: lotj-fly enter <directions from the hatch to the cockpit> | none") end
    if not config.exit then return say("fly.need.exit", "no way out: lotj-fly exit <directions from the cockpit to the hatch> | none") end
    return nil
  end

  -- fly(planet): board at the pad and fly there.
  function api.fly(planet)
    local missing = ready()
    if missing then report(missing); return false end
    if not ports.present() then report(say("fly.present", "not while AFK or botting: flying is not a bot skill")); return false end
    finish()
    run = { planet = planet, stage = "boarding", pads = {}, padIndex = 1 }
    report(say("fly.to", "to %{planet}", { planet = planet }))
    return sendAll({ rules.open(config.ship) })
  end

  local function words(text)
    local out = {}
    for word in text:gmatch("%S+") do if word ~= "none" then out[#out + 1] = word end end
    return out
  end

  local function set(key, value, shown)
    config[key] = value
    ports.save(config)
    report(key .. ": " .. shown)
    return true
  end

  local SETUP = {
    ship = function(rest) return set("ship", rest, rest) end,
    enter = function(rest) return set("enter", words(rest), rest) end,
    exit = function(rest) return set("exit", words(rest), rest) end,
    pad = function(rest)
      local n = tonumber(rest)
      if not n then report(say("fly.pad.usage", "lotj-fly pad <number, from the top of the land list>")); return false end
      return set("pad", n, rest)
    end,
  }
  local ACTIONS = {
    status = function()
      local where = run and say("fly.status.flying", "to %{planet} (%{stage})", { planet = run.planet, stage = run.stage })
        or say("auto.idle", "idle")
      report(say("fly.status", "%{ship} · pad %{pad} · %{where}",
        { ship = config.ship or say("fly.status.noShip", "no ship"), pad = config.pad or 1, where = where }))
      return true
    end,
    stop = function()
      if not run then report(say("fly.idle", "not flying")); return false end
      finish(say("fly.stopped", "stopped"))
      return true
    end,
    clear = function()
      config = {}
      ports.save(config)
      report(say("fly.cleared", "setup cleared"))
      return true
    end,
  }

  -- command(text): the lotj-fly arguments; anything else is a planet.
  function api.command(text)
    text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
    local verb, rest = text:match("^(%S+)%s*(.-)$")
    if ACTIONS[text] then return ACTIONS[text]() end
    if verb and rest ~= "" and SETUP[verb] then return SETUP[verb](rest) end
    if text == "" then
      report(say("fly.usage", "use: lotj-fly <planet> | ship <name> | enter <dirs>|none | exit <dirs>|none | pad <n> | status | stop | clear"))
      return false
    end
    return api.fly(text)
  end

  function api.running() return run ~= nil end
  -- ship(): the ship lotj-fly boards (autocargo buys and sells on it).
  function api.ship() return config.ship end
  -- onLanded(callback): called after a flight walks out at its pad (autocargo).
  function api.onLanded(callback) landed = callback end

  return api
end

return { new = new }
