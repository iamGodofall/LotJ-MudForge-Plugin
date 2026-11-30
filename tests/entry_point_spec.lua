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
  assert(host.activeTheme == "lotj-holocron" and host.appearance.terminal.fontFamily == "fixedsys")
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
  host.post("lotj-scrapper-cockpit", "ready", {})
  host.post("lotj-scrapper-cockpit", "radar", {})
  assert(host.sends[1] == "radar")
  local position = host.last("lotj-scrapper-cockpit", "position")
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

