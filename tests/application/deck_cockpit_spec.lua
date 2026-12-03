-- The deck's cockpit (SHIP-02, src/application/deck.lua with src/domain/cockpit.lua):
-- the heading follows the ship's moves or a FACE, the canopy shows the radar
-- contacts along it, and the canopy menu sends or prefills rare flight commands.
local rules = dofile("src/domain/deck.lua")
local cockpit = dofile("src/domain/cockpit.lua")
local app = dofile("src/application/deck.lua")

local published, sent = {}, {}
local deck = app.new({
  rules = rules, cockpit = cockpit,
  publish = function(message) published[#published + 1] = message end,
  send = function(command) sent[#sent + 1] = command; return true end,
})
local function view()
  for i = #published, 1, -1 do if published[i].event == "view" then return published[i].view end end
end
local function last(event)
  for i = #published, 1, -1 do if published[i].event == event then return published[i] end end
end

deck.ready()
assert(view().cockpit == false, "on the ground: no cockpit")
deck.ship({ aboard = true, piloting = false, space = true }, { gauges = {}, speed = "Sp: 0/100" })
assert(view().cockpit == false, "a passenger has no canopy")

deck.ship({ aboard = true, piloting = true, space = true }, { gauges = {}, speed = "Sp: 50/100" })
local c = view().cockpit
assert(c and c.space and c.hdg == false and #c.blips == 0, "no heading yet: nothing projected")
assert(c.streak == 0.5)

-- Two positions a ship's length apart give the heading.
local contacts = { { name = "Junker 24", category = "ship", x = 0, y = 500, z = 0 } }
deck.radar({ x = 0, y = 0, z = 0 }, contacts)
assert(view().cockpit.hdg == false)
deck.radar({ x = 0, y = 0.4, z = 0 }, contacts)
assert(view().cockpit.hdg == false, "a rounding move is no heading")
deck.radar({ x = 0, y = 10, z = 0 }, contacts)
c = view().cockpit
assert(c.hdg.yaw == 90 and c.source == "move")
assert(#c.blips == 1 and c.blips[1].inView and c.blips[1].name == "Junker 24")
deck.radar({ x = 0, y = 10, z = 0 }, contacts)
assert(view().cockpit.hdg.yaw == 90, "standing still keeps the last heading")

-- FACE turns the canopy to the locked contact.
deck.target({ status = "sent", name = "Junker 24" })
contacts = { { name = "Junker 24", category = "ship", x = 300, y = 10, z = 0 } }
deck.radar({ x = 0, y = 10, z = 0 }, contacts)
assert(deck.face() == true and sent[#sent] == "face Junker 24")
c = view().cockpit
assert(c.hdg.yaw == 0 and c.source == "face" and c.blips[1].inView and c.blips[1].target)
-- A FACE on a ship not on the radar sends, but the heading stays.
deck.target({ status = "sent", name = "Ghost" })
assert(deck.face() == true and view().cockpit.hdg.yaw == 0)

-- The canopy menu: "<id>" or "<id>:<blip index>".
assert(deck.cockpitMenu("autotrack") == true and sent[#sent] == "autotrack")
assert(deck.cockpitMenu("eject") == true and last("prefill").text == "eject ")
assert(deck.cockpitMenu("matchvector:1") == true and sent[#sent] == "matchvector Junker 24")
assert(deck.cockpitMenu("matchvector:9") == false, "no such contact")
assert(deck.cockpitMenu("nothing") == false and deck.cockpitMenu(nil) == false)

-- Landing, leaving the seat or the ship forgets the heading.
deck.ship({ aboard = true, piloting = true, space = false }, { gauges = {}, speed = "Sp: 0/100" })
c = view().cockpit
assert(c and not c.space and c.hdg == false and c.streak == 0)
assert(deck.cockpitMenu("autotrack") == false, "a space command, docked")
deck.ship({ aboard = true, piloting = true, space = true }, { gauges = {}, speed = "Sp: 0/100" })
assert(view().cockpit.hdg == false, "launched again: heading unknown until the ship moves")
deck.ship(nil, nil)
assert(view().cockpit == false)

-- Without the cockpit rules (an older wiring) the deck has no cockpit.
local plain = app.new({ rules = rules, publish = function(m) published[#published + 1] = m end, send = function() return true end })
plain.ship({ aboard = true, piloting = true, space = true }, { gauges = {} })
assert(view().cockpit == false and plain.cockpitMenu("autotrack") == false)

-- A contact whose name could stack commands gets no contact command.
local odd = app.new({ rules = rules, cockpit = cockpit, publish = function(m) published[#published + 1] = m end,
  send = function(command) sent[#sent + 1] = command; return true end })
odd.ship({ aboard = true, piloting = true, space = true }, { gauges = {} })
odd.radar({ x = 0, y = 0, z = 0 }, { { name = "a;quit", category = "ship", x = 0, y = 50, z = 0 } })
odd.radar({ x = 0, y = 5, z = 0 }, { { name = "a;quit", category = "ship", x = 0, y = 50, z = 0 } })
assert(odd.cockpitMenu("matchvector:1") == false)
