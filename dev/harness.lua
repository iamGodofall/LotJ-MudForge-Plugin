-- QA-07 DEV harness. Loaded by dev/main.lua BEFORE the production entry point.
-- MudForge ignores a plugin's reassignment of API names (seen in the client),
-- so the harness hands the production code its host ports through LotjHost:
-- send, sendGMCP, getSession and the timers become recorders, and the
-- widget/GMCP registration calls are recorded and forwarded to the real client.
-- Scenarios then drive the real code: GMCP packets, MUD lines (onLine plus the
-- real trigger engine through feedTriggers), widget messages and timers.
-- Nothing a scenario does reaches the MUD. Uses only APIs from the MudForge
-- guide; `setmetatable`/`debug` are blocked in the client, so none are used.
local state = {
  session = { id = "lotj-dev", connected = true },
  sends = {}, timers = {}, messages = {}, events = {}, gmcp = {}, ids = {}, links = {},
}

local host = {}
LotjHost = host

-- Ports replaced outright: scenarios own the connection and the clock.
function host.send(command)
  state.sends[#state.sends + 1] = command
  return true
end
function host.sendGMCP(package, payload)
  state.sends[#state.sends + 1] = "GMCP " .. tostring(package) .. " " .. tostring(payload)
  return true
end
function host.getSession() return state.session end
function host.addTimer(interval, callback)
  state.timers[#state.timers + 1] = { interval = interval, callback = callback }
  return "dev-" .. #state.timers
end
function host.removeTimer(id)
  local timer = state.timers[tonumber(tostring(id):match("^dev%-(%d+)$") or "")]
  if timer then timer.cancelled = true end
end

-- Registration calls are recorded, then forwarded so the real client still
-- renders widgets and keeps its own bookkeeping.
function host.createWidget(config)
  local id = createWidget(config)
  if id and type(config) == "table" and config.name then state.ids[config.name] = id end
  return id
end
function host.sendWidgetMessage(id, message)
  local key = id == nil and "<nil>" or id
  state.messages[key] = state.messages[key] or {}
  table.insert(state.messages[key], message)
  return sendWidgetMessage(id, message)
end
function host.registerWidgetEvent(id, event, callback)
  local key = id == nil and "<nil>" or id
  state.events[key] = state.events[key] or {}
  state.events[key][event] = callback
  return registerWidgetEvent(id, event, callback)
end
-- UI-16: a pad inside the deck (src/adapters/ui/lotj-pad-host.lua) is driven
-- by its name like a widget: its events and messages are the recorded ones.
function host.mountPad(pad)
  state.ids[pad.id] = pad.id
  state.events[pad.id] = pad.events
  function pad.record(message)
    state.messages[pad.id] = state.messages[pad.id] or {}
    table.insert(state.messages[pad.id], message)
  end
end
-- ROOM-03: the automapper's Mapper API calls are recorded in state.map and
-- never reach the player's real map.
state.map = { rooms = {}, stubs = {}, exits = {}, doors = {}, symbols = {}, walks = {} }
function host.roomExists(vnum) return state.map.rooms[vnum] ~= nil end
function host.getMapRoom(vnum) return state.map.rooms[vnum] end
function host.getExitStubs(vnum) return state.map.stubs[vnum] or {} end
function host.addMapRoom(vnum, fields)
  if state.map.rooms[vnum] then return false end
  local room = { name = "", area = "", x = 0, y = 0, z = 0 }
  for key, value in pairs(fields or {}) do room[key] = value end
  state.map.rooms[vnum] = room
  return true
end
function host.setExitStub(vnum, dir)
  state.map.stubs[vnum] = state.map.stubs[vnum] or {}
  table.insert(state.map.stubs[vnum], dir)
  return true
end
function host.setDoor(vnum, dir, status) state.map.doors[vnum .. dir] = status return true end
function host.setMapExit(from, dir, to) state.map.exits[from .. dir] = to return true end
function host.getPlayerRoom() return state.map.here end
function host.setPlayerRoom(vnum) state.map.here = vnum return true end
function host.setRoomSymbol(vnum, symbol) state.map.symbols[vnum] = symbol return true end
function host.walkTo(vnum) state.map.walks[#state.map.walks + 1] = vnum end
-- HOLOMAP: area lists and symbols read the recorded map; the starter map
-- import is recorded and never merged into the player's real map.
state.map.imports = {}
function host.getAreaRooms(area)
  local list = {}
  for vnum, room in pairs(state.map.rooms) do
    if room.area == area then list[#list + 1] = vnum end
  end
  table.sort(list)
  return list
end
function host.getRoomSymbol(vnum)
  local symbol = state.map.symbols[vnum]
  return symbol and { symbol = symbol } or nil
end
function host.importMapJson(text, done, options)
  state.map.imports[#state.map.imports + 1] = { json = text, options = options }
  if done then done({ success = true, merged = true, roomsAdded = 0 }) end
end
function host.onMapUpdate() end
-- The recorded map needs no loading: it is ready at once, before scenarios run.
function host.onMapReady(callback) callback() end

-- ONB-04: links are recorded, then printed by the real client.
function host.hyperlink(text, action, options)
  state.links[#state.links + 1] = { text = text, action = action, options = options }
  return hyperlink(text, action, options)
end
function host.onGMCPUpdate(package, callback)
  state.gmcp[package] = callback
  return onGMCPUpdate(package, callback)
end

local function oneLine(text)
  return (tostring(text):gsub("%s*\n%s*", " | "))
end

local function context(settle)
  local t = { session = state.session, waiting = 0 }

  function t.check(condition, message)
    if not condition then error(message or "check failed", 0) end
  end
  function t.eq(actual, expected, label)
    if actual ~= expected then
      error(("%s: expected %s, got %s"):format(label or "value", tostring(expected), tostring(actual)), 0)
    end
  end
  function t.send(command) return host.send(command) end
  function t.sends() return state.sends end
  function t.links() return state.links end
  function t.lastSend() return state.sends[#state.sends] end
  function t.gmcp(package, data)
    local handler = state.gmcp[package]
    t.check(handler, "no GMCP handler for " .. package)
    handler(data)
  end
  function t.line(text)
    if onLine then onLine(state.session.id, text, text) end
  end
  -- Runs lines through the plugin's own triggers. feedTriggers runs them after
  -- the current code finishes, so the scenario continues in `after`.
  function t.feed(lines, after)
    t.check(feedTriggers, "feedTriggers is not available")
    t.waiting = t.waiting + 1
    feedTriggers(lines, function()
      t.waiting = t.waiting - 1
      local ok, err = pcall(after or function() end, t)
      if not ok then return settle(false, err) end
      if t.waiting == 0 then settle(true) end
    end)
  end
  function t.post(name, event, data)
    local id = state.ids[name] or name
    local handler = state.events[id] and state.events[id].luamsg
    t.check(handler, "no luamsg handler for widget " .. name)
    handler({ event = event, data = data or {} })
  end
  -- A choice from a widget's mudforge.showMenu menu (the "menuselect" event).
  function t.menu(name, id)
    local key = state.ids[name] or name
    local handler = state.events[key] and state.events[key].menuselect
    t.check(handler, "no menuselect handler for widget " .. name)
    handler({ id = id })
  end
  -- ROOM-03: the recorded Mapper API writes (rooms, stubs, exits, doors, here).
  function t.map() return state.map end
  function t.last(name, event)
    local list = state.messages[state.ids[name] or name] or {}
    for i = #list, 1, -1 do
      if event == nil or list[i].event == event then return list[i] end
    end
  end
  function t.fireTimers(interval)
    for i = 1, #state.timers do
      local timer = state.timers[i]
      if not timer.cancelled and (interval == nil or timer.interval == interval) then
        timer.cancelled = true
        timer.callback()
      end
    end
  end
  function t.disconnect()
    state.session.connected = false
    if onDisconnect then onDisconnect(state.session.id) end
  end
  return t
end

-- Fresh recordings and a reconnected session before every scenario; the
-- production onConnect hook resets the cockpit, target and comms history.
local function reset()
  state.sends, state.timers, state.messages = {}, {}, {}
  state.session.connected = true
  if onConnect then onConnect(state.session.id) end
  state.sends = {}
end

LotjDev = { state = state }

-- Runs scenarios in order and prints one machine-readable line each, then
-- `LOTJDEV SUMMARY passed=N failed=M`. Returns the results table; when a
-- scenario waits on feedTriggers the summary arrives later (onFinish).
function LotjDev.run(list, filter, onFinish)
  local results = { passed = 0, failed = 0, failures = {} }
  local index = 0
  local nextScenario

  local function finish()
    results.summary = ("LOTJDEV SUMMARY passed=%d failed=%d"):format(results.passed, results.failed)
    print(results.summary)
    if onFinish then onFinish(results) end
  end

  nextScenario = function()
    index = index + 1
    local scenario = list[index]
    if not scenario then return finish() end
    if filter and filter ~= "" and not scenario.name:find(filter, 1, true) then return nextScenario() end
    local settled = false
    local function settle(ok, err)
      if settled then return end
      settled = true
      if ok then
        results.passed = results.passed + 1
        print("LOTJDEV PASS " .. scenario.name)
      else
        results.failed = results.failed + 1
        results.failures[#results.failures + 1] = scenario.name
        print("LOTJDEV FAIL " .. scenario.name .. ": " .. oneLine(err))
      end
      nextScenario()
    end
    local ok, err = pcall(reset)
    if not ok then return settle(false, "reset failed: " .. tostring(err)) end
    local t = context(settle)
    ok, err = pcall(scenario.run, t)
    if not ok then return settle(false, err) end
    if t.waiting == 0 then settle(true) end
  end

  nextScenario()
  return results
end

function LotjDev.scenarios()
  local list = {}
  for _, path in ipairs(loadModule("dev/scenarios/index.lua")) do
    list[#list + 1] = loadModule(path)
  end
  return list
end

return LotjDev
