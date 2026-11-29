-- QA-04 acceptance: release regressions across the whole plugin, through the
-- fake host. The version/case matrix is docs/compatibility.md; CI runs this on
-- Lua 5.1.5 and 5.4.8. Still to check in MudForge: desktop and mobile layouts.
local fake_host = dofile("tests/support/fake_host.lua")
local BAR, NAV, COMMS = "lotj-status-bar", "lotj-scrapper-cockpit", "lotj-comms-hub"

-- 1. Reconnect: a full session, a drop and a new connection leave every
--    panel clean and never send anything on its own.
do
  local host = fake_host.new()
  host.loadPlugin()
  for _, id in ipairs({ NAV, COMMS }) do host.post(id, "ready", {}) end
  host.gmcp("Char.Vitals", { hp = 10, maxHp = 20, move = 1, maxMove = 2 })
  host.gmcp("Char.Enemy", { name = "a droid", percent = 50 })
  host.gmcp("Ship.Info", { hull = 1, maxHull = 2, posX = 1, posY = 2, posZ = 3 })
  host.line("You say 'Ready.'")
  for cycle = 1, 3 do
    host.session.connected = false
    host.env.onDisconnect(host.session.id)
    host.session.connected = true
    host.env.onConnect(host.session.id)
    assert(host.last(BAR, "shipVisible").visible == false, "ship row hidden after reconnect " .. cycle)
    assert(host.last(BAR, "enemyInfo").visible == false, "opponent hidden after reconnect " .. cycle)
  end
  assert(host.last(COMMS, "chatReset"), "history cleared on reconnect")
  assert(#host.sends == 0, "reconnecting never sends")
  -- A hook for another session id changes nothing.
  host.gmcp("Ship.Info", { hull = 2, maxHull = 2 })
  host.env.onDisconnect("someone-else")
  assert(host.last(BAR, "shipVisible").visible == true, "other session ids are ignored")
  print("PASS: QA-04 reconnect cycles leave every panel clean")
end

-- 2. Volume: many chat lines and GMCP packets stay bounded and passive.
do
  local host = fake_host.new()
  host.loadPlugin()
  for i = 1, 1000 do host.line("You say 'Message " .. i .. ".'") end
  host.post(COMMS, "ready", {})
  local replayed = 0
  for _, message in ipairs(host.messages[COMMS] or {}) do
    if message.event == "chatMessage" then replayed = replayed + 1 end
  end
  assert(replayed == 250, "history before ready is capped at 250, got " .. replayed)
  for i = 1, 2000 do
    host.gmcp("Char.Vitals", { hp = i % 100, maxHp = 100 })
    host.gmcp("Ship.Info", { speed = i % 50, maxSpeed = 50, posX = i, posY = -i, posZ = 0 })
  end
  assert(host.last(BAR, "vitals").view.hp.text == "0/100")
  assert(host.last(BAR, "shipVisible").hud.speed == "Sp: 0/50")
  assert(#host.sends == 0, "GMCP is passive")
  print("PASS: QA-04 1000 chat lines and 4000 GMCP packets stay bounded")
end

-- 3. Saved data: tables from an older or broken install never stop the load.
do
  local broken = {
    ["lotj-settings"] = { aurebesh = "yes", unknown = { deep = true }, [1] = 5 },
    ["lotj-galaxy-markers"] = { { name = 1, x = "a" }, "junk", { name = "Ok", x = 1, y = 2 } },
  }
  local host = fake_host.new({ tables = broken })
  host.loadPlugin()
  host.post(NAV, "ready", {})
  local systems = host.last(NAV, "galaxy").systems
  local markers = 0
  for _, system in ipairs(systems) do if system.manual then markers = markers + 1 end end
  assert(markers == 1, "only the valid marker survives")
  host.commands.gmap("list")
  for _, name in ipairs({ "lotj-settings", "lotj-galaxy-markers" }) do
    local again = fake_host.new({ tables = { [name] = "not a table" } })
    again.loadPlugin()
  end
  assert(#host.sends == 0)
  print("PASS: QA-04 broken saved tables load with defaults")
end
