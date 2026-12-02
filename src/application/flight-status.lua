-- Flight status use case (NAV-04..07).
-- Ports: events (src/domain/flight-events.lua), setting(key) -> boolean,
-- scan() requests one radar readout, send(command) -> boolean,
-- schedule(ms, callback) -> cancel function or nil, publish(state), tab(name).
--   NAV-04: launch and hyperjump request one radar readout (setting auto_radar).
--   NAV-05: "[Status]: Hyperspace calculations have been completed." arms HYPER;
--           pressing it sends `hyper`; a completed hyperjump disarms it.
--   NAV-06: launch shows the System tab, leaving the ship the Map tab (auto_tabs).
--   NAV-07: chaff stays lit until the game says it cleared, or 20 s at most,
--           as upstream does in case the clear line is missed.

local CHAFF_MS = 20000

local function new(ports)
  local state = { hyperReady = false, chaff = false }
  local cancelChaff

  local function publish()
    ports.publish({ hyperReady = state.hyperReady, chaff = state.chaff })
  end

  local function clearChaff()
    if cancelChaff then cancelChaff() end
    cancelChaff = nil
    state.chaff = false
  end

  local handlers = {
    launch = function()
      state.hyperReady = false
      if ports.setting("auto_radar") then ports.scan() end
      if ports.setting("auto_tabs") then ports.tab("system") end
    end,
    hyperjump = function()
      state.hyperReady = false
      if ports.setting("auto_radar") then ports.scan() end
    end,
    hyperReady = function() state.hyperReady = true end,
    chaff = function()
      clearChaff()
      state.chaff = true
      cancelChaff = ports.schedule(CHAFF_MS, function()
        cancelChaff = nil
        state.chaff = false
        publish()
      end)
    end,
    chaffClear = clearChaff,
    landed = function() state.hyperReady = false end,
    boarded = function() end,
    leftShip = function()
      state.hyperReady = false
      clearChaff()
      if ports.setting("auto_tabs") then ports.tab("map") end
    end,
  }

  -- readLine(line): true when the line was a flight event.
  local function readLine(line)
    local event = ports.events.classify(line)
    if not event then return false end
    handlers[event]()
    publish()
    return true
  end

  -- hyper(): the HYPER key. Sends only after the game said the jump is ready.
  local function hyper()
    if not state.hyperReady then return false end
    return ports.send("hyper")
  end

  local function reset()
    state.hyperReady = false
    clearChaff()
    publish()
  end

  return { readLine = readLine, hyper = hyper, reset = reset, refresh = publish,
    snapshot = function() return { hyperReady = state.hyperReady, chaff = state.chaff } end }
end

return { new = new, CHAFF_MS = CHAFF_MS }
