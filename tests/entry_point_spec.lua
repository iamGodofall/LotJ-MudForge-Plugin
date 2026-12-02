-- Entry point (src/lotj.lua) wiring through the fake host: theme, status bar
-- GMCP routing, timer fallback, lifecycle hooks and scaffolding handlers.
local fake_host = dofile("tests/support/fake_host.lua")

do -- init is passive and registers the GMCP packages the plugin reads
  local host = fake_host.new()
  host.loadPlugin()
  assert(#host.sends == 0, "init must not send")
  for _, package in ipairs({ "Char.Vitals", "Ship.Info", "Ship.System", "Char.Enemy", "Char.Chat" }) do
    assert(host.gmcpHandlers[package], "missing GMCP handler: " .. package)
  end
  assert(host.themes[1].id == "lotj-holocron" and host.activeTheme == "lotj-holocron")
  local theme = host.themes[1]
  assert(theme.skin == "forge" and theme.terminalBackground == "#070a05" and theme.terminalColors.green,
    "the client wears the LotJ console: Forge chassis and a phosphor terminal")
  assert(host.appearance == nil, "loading never changes the terminal font")
  host.commands["lotj-theme"]("off")
  assert(host.activeTheme == "forge")
  host.commands["lotj-theme"]()
  assert(host.activeTheme == "lotj-holocron")
  assert(host.appearance.chat.titleGradient and host.appearance.terminal.borderColor == "#2b2a27",
    "the built-in widgets get the console frame")
  print("PASS: init registers GMCP handlers and applies the theme without sending")
end

do -- theme registration failure leaves the user's theme alone
  local host = fake_host.new({ themeId = false })
  host.loadPlugin()
  assert(host.activeTheme == nil and host.count("setTheme") == 0)
  print("PASS: no setTheme when registerTheme fails")
end

do -- Char.Vitals reaches the status bar as a view, Force only with a positive maxMana
  local host = fake_host.new()
  host.loadPlugin()
  host.gmcp("Char.Vitals", { hp = 10, maxHp = 20, move = 5, maxMove = 9, mana = 0, maxMana = 0, wimpy = 3 })
  local view = host.last("lotj-status-bar", "vitals").view
  assert(view.hp.text == "10/20" and view.move.text == "5/9" and view.force == nil and view.wimpyPct == 15)
  host.gmcp("Char.Vitals", { mana = 7, maxMana = 8 })
  assert(host.last("lotj-status-bar", "vitals").view.force.text == "7/8")
  host.gmcp("Char.Vitals", "not a table")
  print("PASS: vitals route to the status bar with Force gated on maxMana")
end

do -- Char.Enemy strips colour codes; an empty packet hides the opponent
  local host = fake_host.new()
  host.loadPlugin()
  host.gmcp("Char.Enemy", { name = "&Ra &Wstormtrooper", percent = 42 })
  local message = host.last("lotj-status-bar", "enemyInfo")
  assert(message.visible == true and message.enemy.name == "a stormtrooper" and message.enemy.pct == 42)
  host.gmcp("Char.Enemy", {})
  assert(host.last("lotj-status-bar", "enemyInfo").visible == false)
  local html = host.widgets["lotj-status-bar"].properties.content
  assert(html:find("enemy.pct", 1, true), "the HTML must read the key the handler sends")
  print("PASS: opponent name and percent reach the status bar")
end

do -- Char.Chat sets the comlink indicator
  local host = fake_host.new()
  host.loadPlugin()
  host.gmcp("Char.Chat", { commChannel = "1234", commEncrypt = true })
  local channel = host.last("lotj-status-bar", "comlink").channel
  assert(channel.name == "1234" and channel.active == true)
  host.gmcp("Char.Chat", {})
  channel = host.last("lotj-status-bar", "comlink").channel
  assert(channel.name == "" and channel.active == false)
  print("PASS: comlink state reaches the status bar")
end

do -- Ship.Info toggles the ship row; Ship.System without a table clears the location
  local host = fake_host.new()
  host.loadPlugin()
  host.gmcp("Ship.Info", { hull = 5, maxHull = 9, posX = 1, posY = 2, posZ = 3 })
  local ship = host.last("lotj-status-bar", "shipVisible")
  assert(ship.visible == true and ship.ship.hull == 5 and ship.ship.posZ == 3)
  host.gmcp("Ship.Info", {})
  assert(host.last("lotj-status-bar", "shipVisible").visible == false)
  host.gmcp("Ship.System", { x = 1, y = 2 })
  host.gmcp("Ship.System", "not a table")
  assert(#host.sends == 0)
  print("PASS: ship packets update the status bar and tolerate bad payloads")
end

do -- when timers are unavailable, a scheduled readout callback runs at once
  local host = fake_host.new({ timersFail = true })
  host.loadPlugin()
  host.post("lotj-navigation", "ready", {})
  host.post("lotj-navigation", "radar", {})
  assert(host.sends[1] == "radar")
  local position = host.last("lotj-navigation", "position")
  assert(position.scanState == "timeout", "without timers the readout times out immediately")
  print("PASS: scheduling falls back to an immediate callback without timers")
end

do -- lifecycle hooks are safe for the wrong session and when disconnected
  local host = fake_host.new()
  local env = host.loadPlugin()
  env.onConnect("other")
  env.onConnect(host.session.id)
  assert(host.line("Your Coordinates: 1 2 3", "other") == nil, "lines from other sessions are ignored")
  host.session.connected = false
  assert(host.line("(OOC) Pilot: hi") == nil)
  env.onDisconnect(host.session.id)
  assert(env.onCommand("s1", "x") == nil and env.onSend("s1", "x") == nil)
  assert(env.onSaveState("s1") == nil and env.cleanup() == nil)
  assert(#host.sends == 0)
  print("PASS: lifecycle hooks are passive outside the active session")
end

do -- console mode frames the client's widgets, never plugin widgets; off clears them
  local host = fake_host.new({
    widgetSettings = { party = {}, ["plugin-widget-1a2b"] = {}, ["lotj-datapad"] = {} },
    knownWidgets = { terminal = true, chat = true, party = true, status = true },
  })
  host.loadPlugin()
  host.commands["lotj-theme"]()
  assert(host.appearance.party and host.appearance.terminal and host.appearance.chat)
  assert(not host.appearance["plugin-widget-1a2b"] and not host.appearance["lotj-datapad"], "plugin widgets keep their look")
  host.commands["lotj-theme"]("widget status")
  assert(host.appearance.status.borderColor, "a widget named by the player gets the frame")
  host.commands["lotj-theme"]("widget nowhere")
  host.commands["lotj-theme"]("widget")
  host.commands["lotj-theme"]("off")
  assert(host.activeTheme == "forge" and host.appearance.party.borderColor == nil, "off resets the frame fields")
  assert(#host.sends == 0)
  print("PASS: console mode frames built-in widgets and lotj-theme off restores them")
end

do -- without setWidgetAppearance or saved settings the command still answers
  local host = fake_host.new({ widgetSettings = "not a table" })
  host.loadPlugin()
  host.env.LotjNoop = true
  host.commands["lotj-theme"]()
  print("PASS: console mode tolerates odd widget settings")
end

do -- lotj-debug room prints what the room panel saw
  local host = fake_host.new()
  host.loadPlugin()
  host.commands["lotj-debug"]("room")
  host.gmcp("Ship.Info", {})
  host.gmcp("Room.Info", { vnum = 7, name = "Hall" })
  host.commands["lotj-debug"]("gmcp")
  host.commands["lotj-debug"]()
  local printed = {}
  for _, call in ipairs(host.calls) do
    if call[1] == "print" and tostring(call[2]):find("^LOTJ debug") then printed[#printed + 1] = call[2] end
  end
  assert(printed[1]:find("Room.Info") and printed[#printed]:find("usage"), table.concat(printed, " | "))
  local joined = table.concat(printed, " | ")
  assert(joined:find("Ship.Info ×1 @[%d:]+: {}") and joined:find("Room.Info ×1"), "lotj-debug gmcp: " .. joined)
  print("PASS: lotj-debug room")
end

do -- console look: Navigation, Comms Hub and status bar carry the console skin and a hull title bar
  local host = fake_host.new()
  host.loadPlugin()
  for _, name in ipairs({ "lotj-status-bar", "lotj-comms", "lotj-navigation" }) do
    local widget = host.widgets[name]
    assert(widget.properties.content:find("LotJ console skin", 1, true), name .. " has the console skin")
  end
  local status = host.widgets["lotj-status-bar"].config.appearance
  assert(status.titleGradient:find("#8d8778", 1, true), "the status bar paints its title bar as the hull")
  -- With the deck, Navigation and the Comms Hub are bare pads: no title bar or border, a drag strip on top.
  for _, name in ipairs({ "lotj-comms", "lotj-navigation" }) do
    local widget = host.widgets[name]
    assert(widget.config.appearance.showTitleBar == false and widget.config.appearance.borderStyle == "none", name .. " is bare")
    assert(widget.properties.content:find('id="lotj-grip"', 1, true), name .. " has a drag strip")
    local placed
    for _, m in ipairs(host.moves) do if m.id == name then placed = placed or m end end
    assert(placed, name .. " is placed on load, where its drags start from")
    local moved = #host.moves
    host.events[name].luamsg({ event = "grip", data = { dx = 5, dy = -9999 } })
    local last = host.moves[#host.moves]
    assert(#host.moves == moved + 1 and last.y == 0 and last.x > 0, name .. " moves by the strip, never off the top")
    host.events[name].luamsg({ event = "grip", data = {} })
    assert(#host.moves == moved + 1, "a delta without numbers moves nothing")
  end
  -- A theme change redraws both in the clan's colours; the hub replays its chat.
  host.post("lotj-deck", "ready", {})
  host.post("lotj-comms", "ready", {})
  host.line("(OOC) Ana: hi there")
  local before = #host.messages["lotj-comms"]
  host.post("lotj-deck", "theme", { id = "empire" })
  host.post("lotj-comms", "ready", {})
  local replayed = host.last("lotj-comms", "chatMessage")
  assert(#host.messages["lotj-comms"] > before and replayed, "the hub gets its chat again after the redraw")
  assert(host.widgets["lotj-comms"].properties.content:find("#ff5a45", 1, true), "the hub in the Empire's red")
  assert(host.widgets["lotj-navigation"].properties.content:find("#ff5a45", 1, true), "Navigation too")
  local skin = dofile("tests/support/load_env.lua")("src/adapters/ui/lotj-console-skin.lua", setmetatable({}, { __index = _G }))()
  assert(skin.apply("<p>no style</p>") == "<p>no style</p>", "a page without <style> is left alone")
  local bare = skin.themed(nil)
  assert(bare.place(nil, 1, 2) == false and bare.place("w", "x", 2) == false)
  assert(bare.apply("<p>no style</p>") == "<p>no style</p>" and bare.apply("<style></style>"):find("lotj-grip", 1, true))
  print("PASS: console skin on the pre-kit widgets; bare and themed with the deck")
end
