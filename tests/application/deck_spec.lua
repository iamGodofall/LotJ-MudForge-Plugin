-- Fixed deck use case (src/application/deck.lua).
local rules = dofile("src/domain/deck.lua")
local app = dofile("src/application/deck.lua")

local published, sent, opened, walked, floors, recentered = {}, {}, {}, {}, {}, 0
local deck = app.new({
  rules = rules,
  publish = function(message) published[#published + 1] = message end,
  send = function(command) sent[#sent + 1] = command; return command ~= "offline" end,
  open = function(name) opened[#opened + 1] = name; return true end,
  walk = function(vnum) walked[#walked + 1] = vnum end,
  floor = function(z) floors[#floors + 1] = z end,
  recenter = function() recentered = recentered + 1 end,
})
local function last(event)
  for i = #published, 1, -1 do if published[i].event == event then return published[i] end end
end

deck.ready()
local view = last("view").view
assert(view.place == "ground" and view.room == false and view.map == false and #view.places == 0)
assert(#view.keys == 4 and #view.lookKeys == 3 and #view.helmKeys == 0 and view.weapon == "laser")
assert(#view.dock == 3 and view.dock[2].label == "CM" and view.dock[3].id == "inventory", "only usable dock keys")
assert(#view.stations == 3 and view.stations[1].active and not view.stations[2].active)
assert(#view.filters == 6 and view.filters[1].active and view.channel == "all" and view.throttle == false)

deck.vitals({ hp = { text = "10/20", pct = 50 } })
assert(last("view").view.top.items[1].label == "HP 10/20")
deck.ship({ aboard = true, piloting = true, space = true }, { gauges = { { id = "shield", text = "1/2", pct = 50 } }, speed = "Sp: 1/2" })
view = last("view").view
assert(view.place == "ship" and view.top.title == "AT HELM" and view.dock[3].id == "map" and #view.systems.rows == 1)
assert(view.systems.speed.max == 2 and view.throttle == true)
-- One place per value: no top bar label is repeated in SHIP SYSTEMS.
for _, item in ipairs(view.top.items) do
  for _, row in ipairs(view.systems.rows) do assert(not item.label:find(row.label, 1, true), item.label) end
end
assert(deck.speed(1) == true and sent[#sent] == "speed 1")
assert(deck.speed(9) == true and sent[#sent] == "speed 2", "clamped to the ship's max")
assert(deck.speed("x") == false)
deck.enemy({ name = "a droid", pct = 40 })
assert(last("view").view.combat == true and last("view").view.enemy.name == "a droid")

-- Radar and target.
deck.target({ status = "sent", name = "Junker 24" })
deck.radar({ x = 0, y = 0, z = 0 }, { { name = "Junker 24", x = 3, y = 4, z = 0 } })
view = last("view").view
assert(view.contacts[1].dist == 5 and view.contacts[1].target == true and view.target.name == "Junker 24")
deck.target({ status = "none" })
assert(last("view").view.contacts[1].target == false)

-- Room, holomap and places.
deck.room({ name = "Hall | Spaceport", exits = { { dir = "north" } } })
deck.map({ area = "Spaceport", current = 1, nodes = { { num = 1, name = "Hall" } } })
view = last("view").view
assert(view.room.name == "Hall" and view.room.exits[1].label == "N" and view.places[1].here)

-- Chat: the RP LOG tags the line; unread counts while another channel is open.
deck.chat({ channel = "local", sender = "Ruhn", text = "Bay fee." }, 7)
local tag = last("tag")
assert(tag.id == 7 and tag.channel == "local" and tag.tag == "SAY" and tag.sender == "Ruhn")
assert(last("view").view.filters[2].label == "SAY", "ALL shows everything: nothing unread")
deck.selectChannel("tell")
deck.chat({ channel = "clan", text = "crates" }, 8)
assert(last("tag").sender == "" and last("view").view.filters[4].label == "CLAN·1")
deck.chat({ channel = "broadcast" })
assert(last("tag").id == 8, "no line id, no tag")
assert(last("view").view.dock[2].label == "CM·1")
deck.chat({ channel = "tell", text = "dawn" }, 9)
assert(last("view").view.filters[3].label == "TELL", "the open channel stays read")
deck.chat("junk")
deck.selectChannel("clan")
view = last("view").view
assert(view.channel == "clan" and view.filters[4].active and view.filters[4].label == "CLAN")

-- Keys: send, prefill; unusable keys do nothing.
deck.ship({ aboard = true, piloting = true, space = false }, nil)
assert(deck.key("autopilot") == true and sent[#sent] == "autopilot")
assert(deck.key("launch") == true and last("prefill").text == "launch ")
assert(deck.key("land") == false, "no land while docked")
deck.ship(nil, nil)
assert(deck.speed(1) == false, "no throttle off the controls")
assert(deck.key("sayto", "Ruhn") == true and last("prefill").text == "sayto Ruhn ")

-- Exits.
assert(deck.exit("north") == true and sent[#sent] == "north")
assert(deck.exit("north", true) == true and sent[#sent] == "scan north")
assert(deck.exit("portal") == false)

-- Stations and the window dock.
assert(deck.station("nav") == true and opened[#opened] == "nav")
assert(deck.station("eng") == true and opened[#opened] == "systems")
assert(deck.station("arms") == false and deck.station("pilot") == false)
assert(deck.dock("datapad") == true and opened[#opened] == "datapad")
assert(deck.dock("map") == true and deck.dock("comms") == true)
assert(deck.dock("inventory") == true and sent[#sent] == "inventory")
assert(deck.dock("lift") == false)

-- Target panel.
assert(deck.lockTarget() == false and deck.face() == false, "no target yet")
assert(deck.lockTarget("Junker 32") == true and sent[#sent] == "target Junker 32")
deck.target({ status = "selected", name = "Junker 24" })
assert(deck.lockTarget("  ") == true and sent[#sent] == "target Junker 24")
assert(deck.face() == true and sent[#sent] == "face Junker 24")
assert(deck.weapon("rock") == false and deck.weapon("missile") == true and last("view").view.weapon == "missile")
assert(deck.fire() == true and sent[#sent] == "fire missile")
assert(deck.hyperspace() == false)
deck.flight({ hyperReady = true })
assert(deck.hyperspace() == true and sent[#sent] == "hyperspace")

-- Holomap.
deck.walk(4); deck.floor(1); deck.recenter()
assert(walked[1] == 4 and floors[1] == 1 and recentered == 1)
assert(deck.view().place == "ground")

-- The requirements check hides keys and blocks their commands.
local denied = { search = true }
local checked = app.new({ rules = rules, publish = function(message) published[#published + 1] = message end,
  send = function(command) sent[#sent + 1] = command; return true end,
  allowed = function(id) return not denied[id] end })
checked.refresh()
assert(last("view").view.keys[1].id == "scan", "search is not usable: not shown")
assert(checked.key("search") == false)
-- Without the optional ports nothing opens or walks.
local bare = app.new({ rules = rules, publish = function() end, send = function() return true end })
assert(bare.station("nav") == false and bare.dock("datapad") == false)
bare.walk(1); bare.floor(1); bare.recenter()
print("PASS: deck gathers state, publishes the view, tags chat and turns keys into commands")
