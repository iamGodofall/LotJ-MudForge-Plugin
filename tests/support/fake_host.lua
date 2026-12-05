-- Recording fake of the MudForge host APIs the plugin uses, for offline specs.
-- Every API call is appended to host.calls as { name, ... }. Unknown globals stay
-- nil, so `if someGlobal then` checks behave as in the client.
local load_env = dofile("tests/support/load_env.lua")

local function new(options)
  options = options or {}
  local host = {
    calls = {}, widgets = {}, events = {}, messages = {}, gmcpHandlers = {},
    commands = {}, triggers = {}, timers = {}, sends = {}, themes = {},
    session = { id = options.sessionId or "s1", connected = options.connected ~= false },
    window = options.window or { width = 1280, height = 800 },
    room = options.room,
  }

  local function record(name, ...)
    host.calls[#host.calls + 1] = { name, ... }
  end

  local api = {}
  local function define(name, fn)
    api[name] = function(...)
      record(name, ...)
      return fn(...)
    end
  end

  define("getWindowSize", function() return host.window end)
  define("getSession", function() return host.session end)
  define("createWidget", function(config)
    if options.failWidget and options.failWidget[config.name] then return nil end
    host.widgets[config.name] = { config = config, visible = config.visible ~= false, properties = {} }
    return config.name
  end)
  define("destroyWidget", function(id) host.widgets[id] = nil end)
  define("setActiveWidget", function() end)
  define("setWidgetProperty", function(id, property, value)
    if host.widgets[id] then host.widgets[id].properties[property] = value end
  end)
  define("getWidgetProperty", function(id, property)
    local widget = host.widgets[id]
    if not widget then return nil end
    if property == "visible" then return widget.visible end
    return widget.properties[property]
  end)
  -- UI-16: a pad inside the deck is not a MudForge widget: the client would only
  -- warn "no widget with id" (live 2026-12-03, the ◈ DECK key), so a spec fails.
  local function native(id)
    assert(not (host.widgets[id] and host.widgets[id].hosted), "MudForge call on a pad inside the deck: " .. tostring(id))
    return host.widgets[id]
  end
  define("showWidget", function(id) if native(id) then host.widgets[id].visible = true end end)
  define("hideWidget", function(id) if native(id) then host.widgets[id].visible = false end end)
  host.moves = {}
  define("moveWidget", function(id, x, y) host.moves[#host.moves + 1] = { id = id, x = x, y = y } end)
  define("resizeWidget", function() end)
  define("registerWidgetEvent", function(id, event, callback)
    id = id == nil and "<nil>" or id -- the client would warn; specs can still fire it
    host.events[id] = host.events[id] or {}
    host.events[id][event] = callback
  end)
  define("sendWidgetMessage", function(id, message)
    host.messages[id] = host.messages[id] or {}
    table.insert(host.messages[id], message)
  end)
  host.prompts = {}
  define("focusPrompt", function(text) host.prompts[#host.prompts + 1] = text or false end)
  define("registerTheme", function(theme)
    host.themes[#host.themes + 1] = theme
    return options.themeId ~= false and theme.id or nil
  end)
  define("setTheme", function(id) host.activeTheme = id end)
  define("setWidgetAppearance", function(id, settings)
    if options.knownWidgets and not options.knownWidgets[id] then return false end
    host.appearance = host.appearance or {}
    host.appearance[id] = settings
    return true
  end)
  define("getWidgetSettings", function() return options.widgetSettings end)
  define("onGMCPUpdate", function(package, callback) host.gmcpHandlers[package] = callback end)
  -- options.gmcp: the packets MudForge already stored ({ ["Room.Info"] = {...} }).
  if options.gmcp then define("getGMCPData", function(package) return options.gmcp[package] end) end
  host.descriptions = {}
  define("registerCommand", function(name, callback, description)
    host.commands[name], host.descriptions[name] = callback, description
  end)
  define("addTrigger", function(pattern, callback, regex)
    local trigger = { pattern = pattern, callback = callback, regex = regex, enabled = true }
    if type(regex) == "table" then
      trigger.options, trigger.regex, trigger.enabled = regex, regex.type == "regex", regex.enabled ~= false
    end
    host.triggers[#host.triggers + 1] = trigger
    return #host.triggers
  end)
  define("enableTrigger", function(id) host.triggers[id].enabled = true end)
  define("disableTrigger", function(id) host.triggers[id].enabled = false end)
  -- Offline stand-in for the client's trigger engine: plain triggers match as
  -- substrings; regex triggers only support the `(.*?)` and `\.` the plugin
  -- uses today. Runs synchronously; the client runs the batch afterwards.
  define("feedTriggers", function(lines, onDone)
    if type(lines) == "string" then lines = { lines } end
    for _, line in ipairs(lines) do
      for _, trigger in ipairs(host.triggers) do
        if trigger.regex then
          local pattern = trigger.pattern:gsub("%(%.%*%?%)", "(.-)"):gsub("\\%.", "%%.")
          local captures = { line:match(pattern) }
          if captures[1] then trigger.callback({ line, (table.unpack or unpack)(captures) }, line, captures) end
        elseif line:find(trigger.pattern, 1, true) then
          trigger.callback({ line }, line, {})
        end
      end
    end
    if onDone then onDone(0, #lines) end
  end)
  host.links = {}
  define("hyperlink", function(text, action, linkOptions)
    host.links[#host.links + 1] = { text = text, action = action, options = linkOptions }
  end)
  host.handlers = {}
  -- Every handler of an event runs (the deck and the ground map both follow windowResize).
  local listeners = {}
  define("on", function(name, fn)
    if not listeners[name] then
      local list = {}
      listeners[name] = list
      host.handlers[name] = function(...) for _, each in ipairs(list) do each(...) end end
    end
    table.insert(listeners[name], fn)
  end)
  define("emit", function() end)
  -- As MudForge: started while disconnected, addTimer starts nothing, returns ""
  -- and warns "addTimer did nothing · not connected to the server" (live 2026-12-04).
  host.warnings = {}
  define("addTimer", function(interval, callback)
    if options.timersFail then return "" end
    if not host.session or not host.session.connected then
      host.warnings[#host.warnings + 1] = "addTimer did nothing: not connected to the server"
      return ""
    end
    host.timers[#host.timers + 1] = { interval = interval, callback = callback }
    return tostring(#host.timers)
  end)
  define("removeTimer", function(id)
    local timer = host.timers[tonumber(id)]
    if timer then timer.cancelled = true end
  end)
  define("send", function(command) host.sends[#host.sends + 1] = command end)
  host.executed = {}
  if not options.noExecute then
    -- options.runCommands: as MudForge, a line naming a plugin command runs it
    -- (a leading "/" ignored, the rest as its argument) before returning.
    define("executeCommand", function(command)
      host.executed[#host.executed + 1] = command
      local name, rest = command:match("^%s*/?(%S+)%s*(.-)%s*$")
      local handler = options.runCommands and name and host.commands[name:lower()]
      if handler then handler(rest) end
    end)
  end
  host.files = {}
  define("appendPluginFile", function(name, text)
    if options.appendFails then return false end
    host.files[name] = (host.files[name] or "") .. text
    return true
  end)
  host.gmcpSent, host.tables = {}, options.tables or {}
  define("sendGMCP", function(package, payload)
    host.gmcpSent[#host.gmcpSent + 1] = { package, payload }
    return host.session.connected
  end)
  host.macros = {}
  define("addMacro", function(key, action, macroOptions)
    host.macros[#host.macros + 1] = { key = key, action = action, options = macroOptions,
      enabled = not macroOptions or macroOptions.enabled ~= false }
    return #host.macros
  end)
  define("enableMacro", function(id) host.macros[id].enabled = true; return true end)
  define("disableMacro", function(id) host.macros[id].enabled = false; return true end)
  -- Presses a bound key the way the client does: text is typed, a function is called.
  function host.press(key)
    for index = #host.macros, 1, -1 do
      local macro = host.macros[index]
      if macro.key == key and macro.enabled then
        if type(macro.action) == "function" then return macro.action(key) end
        host.sends[#host.sends + 1] = macro.action
        return true
      end
    end
    return false
  end
  -- addPaletteCommand(options): the command palette (Ctrl+K); run(title) runs a row the way the player does.
  host.palette = {}
  define("addPaletteCommand", function(paletteOptions)
    if type(paletteOptions) ~= "table" or type(paletteOptions.title) ~= "string" or type(paletteOptions.run) ~= "function" then return nil end
    host.palette[#host.palette + 1] = paletteOptions
    return "plugin:lotj:" .. (paletteOptions.id or paletteOptions.title)
  end)
  function host.runPalette(title)
    for _, row in ipairs(host.palette) do if row.title == title then row.run(); return true end end
    return false
  end
  define("loadTable", function(name) return host.tables[name] end)
  define("saveTable", function(name, data)
    local copy = {}
    for key, value in pairs(data) do copy[key] = value end
    host.tables[name] = copy
    return true
  end)
  define("getCurrentRoom", function() return host.room end)
  define("getPlayerRoom", function() return host.room and host.room.id end)
  define("setPlayerRoom", function(vnum) host.playerRoom = vnum end)
  -- ROOM-03: a small in-memory map for the Mapper API calls the plugin makes.
  host.map = { rooms = {}, stubs = {}, doors = {}, exits = {}, walks = {} }
  define("roomExists", function(vnum) return host.map.rooms[vnum] ~= nil end)
  define("getMapRoom", function(vnum) return host.map.rooms[vnum] end)
  define("getExitStubs", function(vnum) return host.map.stubs[vnum] or {} end)
  define("addMapRoom", function(vnum, fields)
    if host.map.rooms[vnum] then return false end
    local room = { name = "", area = "", x = 0, y = 0, z = 0 }
    for key, value in pairs(fields or {}) do room[key] = value end
    host.map.rooms[vnum] = room
    return true
  end)
  define("setExitStub", function(vnum, dir)
    host.map.stubs[vnum] = host.map.stubs[vnum] or {}
    table.insert(host.map.stubs[vnum], dir)
    return true
  end)
  define("setDoor", function(vnum, dir, status) host.map.doors[vnum .. dir] = status; return true end)
  define("setMapExit", function(from, dir, to) host.map.exits[from .. dir] = to; return true end)
  define("walkTo", function(vnum, done) host.map.walks[#host.map.walks + 1] = { vnum = vnum, done = done } end)
  define("setRoomColor", function() end)
  define("setRoomSymbol", function() end)
  -- HOLOMAP: area lists, symbols and the starter map import.
  host.map.symbols, host.map.imports = {}, {}
  define("getAreaRooms", function(area)
    local list = {}
    for vnum, room in pairs(host.map.rooms) do
      if room.area == area then list[#list + 1] = vnum end
    end
    table.sort(list)
    return list
  end)
  define("getRoomSymbol", function(vnum)
    local symbol = host.map.symbols[vnum]
    return symbol and { symbol = symbol } or nil
  end)
  define("importMapJson", function(text, done, importOptions)
    host.map.imports[#host.map.imports + 1] = { json = text, done = done, options = importOptions }
  end)
  define("onMapUpdate", function(callback) host.mapUpdate = callback end)
  -- The client keeps every onMapReady callback: host.mapReady is the latest
  -- one, host.mapReadyAll() runs them all in order.
  local readyCallbacks = {}
  define("onMapReady", function(callback)
    readyCallbacks[#readyCallbacks + 1] = callback
    host.mapReady = callback
  end)
  function host.mapReadyAll()
    for _, fn in ipairs(readyCallbacks) do fn() end
  end
  -- json.encode keeps the table it was given (host.encoded) and returns a tag.
  host.encoded = {}
  api.json = { encode = function(value)
    host.encoded[#host.encoded + 1] = value
    return "json#" .. #host.encoded
  end }
  define("onRoomChange", function(callback) host.roomChange = callback end)
  define("onMapRoomClick", function(callback) host.mapRoomClick = callback end)

  -- options.protectApi mirrors MudForge: assigning a global that names a host
  -- API is ignored, so the API stays in place (seen in the client, QA-07).
  -- Globals MudForge does not give plugins (guide: "not available"), so a
  -- spec fails the way the client does.
  local ABSENT = { setmetatable = true, getmetatable = true, loadstring = true, load = true, debug = true,
    collectgarbage = true, getfenv = true, setfenv = true, coroutine = true, package = true }
  -- QA-07 host port (UI-16): a pad inside the deck (lotj-pad-host.lua) shows
  -- up as a widget of its name: host.widgets[name] (config, visible,
  -- properties.content), host.events[name] and host.messages[name].
  local lotjHost = { mountPad = function(pad)
    host.widgets[pad.id] = pad
    host.events[pad.id] = pad.events
    function pad.record(message)
      host.messages[pad.id] = host.messages[pad.id] or {}
      table.insert(host.messages[pad.id], message)
    end
    pad.hosted = true
  end }
  local env = setmetatable({}, {
    __index = function(_, key)
      if api[key] then return api[key] end
      if key == "LotjHost" then return lotjHost end -- the DEV harness sets its own
      if ABSENT[key] then return nil end
      return _G[key]
    end,
    __newindex = function(t, key, value)
      if options.protectApi and api[key] then return end
      rawset(t, key, value)
    end,
  })
  api.loadModule = function(path) return load_env(path, env)() end
  api.print = function(...) record("print", ...) end
  host.env = env

  function host.loadPlugin()
    load_env("src/lotj.lua", env)()
    if env.init then env.init() end
    return env
  end

  function host.gmcp(package, data)
    local handler = assert(host.gmcpHandlers[package], "no GMCP handler for " .. package)
    handler(data)
  end

  function host.line(text, sessionId)
    if env.onLine then return env.onLine(sessionId or host.session.id, text, text) end
  end

  function host.post(widgetId, event, data)
    local handlers = assert(host.events[widgetId], "no events for widget " .. tostring(widgetId))
    local luamsg = assert(handlers.luamsg, "no luamsg handler for " .. tostring(widgetId))
    luamsg({ event = event, data = data })
  end

  function host.last(widgetId, event)
    local list = host.messages[widgetId] or {}
    for i = #list, 1, -1 do
      if event == nil or list[i].event == event then return list[i] end
    end
  end

  function host.fireTimers(interval)
    for _, timer in ipairs(host.timers) do
      if not timer.cancelled and (interval == nil or timer.interval == interval) then
        timer.cancelled = true
        timer.callback()
      end
    end
  end

  function host.count(name)
    local n = 0
    for _, call in ipairs(host.calls) do if call[1] == name then n = n + 1 end end
    return n
  end

  return host
end

return { new = new }
