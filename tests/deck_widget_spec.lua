-- The fixed deck through the fake host: one locked widget over the window,
-- MudForge's own widgets hidden, fed by GMCP, game lines, chat and the room,
-- and its commands, keys and station screens wired.
local fake_host = dofile("tests/support/fake_host.lua")
local D = "lotj-deck"

local host = fake_host.new()
host.loadPlugin()
local deck = assert(host.widgets[D], "the deck exists")
local look = deck.config.appearance
assert(look.showTitleBar == false and look.movable == false and look.resizable == false, "locked, no title bar")
assert(deck.config.position.x == 0 and deck.config.size.width == host.window.width, "covers the window")
local hidden = {}
for _, call in ipairs(host.calls) do if call[1] == "hideWidget" then hidden[call[2]] = true end end
for _, id in ipairs({ "terminal", "chat", "group", "status", "map", "lotj-status-bar", "lotj-room-panel", "lotj-launcher" }) do
  assert(hidden[id], id .. " is hidden behind the deck")
end

host.post(D, "ready", {})
assert(host.last(D, "view").view.place == "ground")

-- GMCP feeds (partial packets merge).
host.gmcp("Char.Vitals", { hp = 10, maxHp = 20, move = 5, maxMove = 9 })
host.gmcp("Char.Vitals", { hp = 12 })
assert(host.last(D, "view").view.vitals[1] == "HP 12/20   MV 5/9")
host.gmcp("Ship.Info", { hull = 5, maxHull = 9, posX = 1, posY = 2, posZ = 3, piloting = true })
local view = host.last(D, "view").view
assert(view.place == "ship" and view.ship.gauges[2].text == "5/9", "aboard: the ship column shows")
host.gmcp("Ship.Info", {})
assert(host.last(D, "view").view.place == "ground", "off the ship")
host.gmcp("Char.Enemy", { name = "&Ra droid", percent = 30 })
assert(host.last(D, "view").view.enemy.name == "a droid")

-- Game lines reach the terminal; chat reaches the log.
host.line("You say 'Ready.'")
assert(host.last(D, "line").text == "You say 'Ready.'")
assert(host.last(D, "view").view.log[1].text == "Ready.")

-- The room CRT; description lines printed before Room.Info leave the terminal.
host.line("Docking Bay 94")
host.line("A wide hangar under a rusted dome.")
host.line("")
host.gmcp("Room.Info", { vnum = 94, name = "Docking Bay 94", exits = { north = 95 } })
assert(host.last(D, "retract").lines[1] == "A wide hangar under a rusted dome.")
assert(host.last(D, "view").view.room.name == "Docking Bay 94")

-- Command slot, quick keys, channels, station screens.
host.post(D, "submit", { text = "look" })
assert(host.sends[#host.sends] == "look")
host.post(D, "key", { id = "score" })
assert(host.sends[#host.sends] == "score")
host.post(D, "channel", { name = "ooc" })
assert(host.last(D, "view").view.channel == "ooc")
host.post(D, "open", { station = "datapad" })
assert(host.widgets["lotj-datapad"].visible == true, "DATAPAD FULL opens the datapad window")
host.post(D, "open", { station = "nav" })
assert(host.widgets["lotj-scrapper-cockpit"].visible == true)
host.post(D, "open", { station = "comms" })
host.post(D, "open", { station = "systems" })
host.post(D, "open", { station = "nowhere" })
host.post(D, "unknown", {})

-- Window resize and the layout lock.
host.handlers.windowResize({ width = 1600, height = 1000 })
host.commands["lotj-layout"]("unlock")
assert(host.appearance[D].movable == true)
host.commands["lotj-layout"]("lock")
assert(host.appearance[D].movable == false)
host.commands["lotj-layout"]()
print("PASS: the deck covers the window, hides MudForge's widgets and is fed by the game")

-- Switched off: no deck, the old widgets stay.
local off = fake_host.new({ tables = { ["lotj-settings"] = { deck = false } } })
off.loadPlugin()
assert(off.widgets[D] == nil and off.commands["lotj-layout"] == nil)
print("PASS: lotj-set deck off keeps MudForge's widgets")
