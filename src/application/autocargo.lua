-- Autocargo use case (UTIL-05): LotJCommunity Autocargo 2.0 on top of
-- lotj-fly (NAV-11). A route of planets with one cargo each: at planet i it
-- buys cargo i, flies to planet i+1 (the last goes back to the first), sells
-- it there, buys that planet's cargo, and so on. Start at the first planet's
-- pad, outside the ship, with an empty cargo bay.
-- `lotj-cargo planet <name> | cargo <type> | capacity <units> | start | pause
-- | resume | stop | status | clear`. The route is saved per world.
-- Trading and flying are not bot skills (HELP BOTTING): this runs only while
-- the player is at the screen, never while AFK or under the BOTTING flag.
-- ports: rules (src/domain/autocargo.lua), flight { fly(planet), ship() },
-- send(command) -> boolean, report(text), present() -> boolean,
-- load() -> route | nil, save(route).

local function new(ports)
  local rules, flight = ports.rules, ports.flight
  local stored = ports.load()
  stored = type(stored) == "table" and stored or {}
  local route = { planets = stored.planets or {}, cargo = stored.cargo or {}, capacity = stored.capacity }
  local run -- { leg, stage = "buying" | "flying" | "selling" | "paused", pause, profit, tax }
  local api = {}

  local function report(text) ports.report("LOTJ cargo · " .. text) end
  local function save() ports.save(route) end
  local function nextLeg(leg) return leg % #route.planets + 1 end

  local function stop(why)
    run = nil
    report(why)
  end

  local function send(command)
    if ports.send(command) then return true end
    stop("offline: stopped")
    return false
  end

  local function fly()
    run.stage = "flying"
    flight.fly(route.planets[nextLeg(run.leg)])
  end

  local function buy()
    run.stage = "buying"
    return send(rules.buy(flight.ship(), route.cargo[run.leg], route.capacity))
  end

  local handlers = {
    purchased = function()
      if run.stage ~= "buying" then return end
      if run.pause then run.stage = "paused"; return report("paused here: lotj-cargo resume flies on") end
      fly()
    end,
    sold = function()
      if run.stage ~= "selling" then return end
      run.leg = nextLeg(run.leg)
      buy()
    end,
    noSpace = function() stop("no free cargo space: sell what is aboard, then start again with an empty bay") end,
    profit = function(data) run.profit, run.tax = run.profit + data.profit, run.tax + data.tax end,
  }

  -- landed(): lotj-fly walked out at the next planet: sell there.
  function api.landed()
    if not run or run.stage ~= "flying" then return end
    run.stage = "selling"
    send(rules.sell(flight.ship(), route.cargo[run.leg], route.capacity))
  end

  -- line(text): one game line.
  function api.line(text)
    if not run then return end
    local event, data = rules.classify(text)
    if not event then return end
    if not ports.present() then return stop("stopped: AFK or botting (cargo runs are not a bot skill)") end
    handlers[event](data)
  end

  local function totals()
    return run and ("profit " .. run.profit .. " · tax " .. run.tax) or "no run"
  end

  local SETUP = {
    planet = function(rest) route.planets[#route.planets + 1] = rest; save(); report("planet " .. #route.planets .. ": " .. rest) end,
    cargo = function(rest) route.cargo[#route.cargo + 1] = rest; save(); report("cargo " .. #route.cargo .. ": " .. rest) end,
    capacity = function(rest)
      local n = tonumber(rest)
      if not n then return report("lotj-cargo capacity <units>") end
      route.capacity = n
      save()
      report("capacity " .. n)
    end,
  }
  local ACTIONS = {
    start = function()
      local missing = rules.check(route, flight.ship())
      if missing then return report(missing) end
      if not ports.present() then return report("not while AFK or botting: cargo runs are not a bot skill") end
      run = { leg = 1, profit = 0, tax = 0 }
      report("buying " .. route.cargo[1] .. " at " .. route.planets[1])
      buy()
    end,
    pause = function()
      if not run then return report("no run") end
      run.pause = true
      report("pausing after the next purchase")
    end,
    resume = function()
      if not run or run.stage ~= "paused" then return report("nothing paused") end
      if not ports.present() then return report("not while AFK or botting") end
      run.pause = nil
      fly()
    end,
    stop = function()
      if not run then return report("no run") end
      stop("stopped · " .. totals())
    end,
    status = function()
      local legs = {}
      for i, planet in ipairs(route.planets) do legs[i] = planet .. " (" .. (route.cargo[i] or "?") .. ")" end
      local where = run and (run.stage .. " on leg " .. run.leg) or "idle"
      report(table.concat(legs, " → ") .. " · capacity " .. tostring(route.capacity) .. " · " .. where .. " · " .. totals())
    end,
    clear = function()
      route, run = { planets = {}, cargo = {} }, nil
      save()
      report("route cleared")
    end,
  }

  -- command(text): the lotj-cargo arguments.
  function api.command(text)
    text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
    local verb, rest = text:match("^(%S+)%s*(.-)$")
    if ACTIONS[text] then ACTIONS[text](); return run ~= nil end
    if verb and rest ~= "" and SETUP[verb] then SETUP[verb](rest); return true end
    report("use: lotj-cargo planet <name> | cargo <type> | capacity <units> | start | pause | resume | stop | status | clear")
    return false
  end

  function api.running() return run ~= nil end

  return api
end

return { new = new }
