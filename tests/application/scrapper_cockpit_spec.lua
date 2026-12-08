-- The radar readout use case (src/application/scrapper-cockpit.lua): which game lines are
-- rows of a scan, so the deck's CONTACTS shows them and they may leave the RP LOG.
local App = dofile("src/application/scrapper-cockpit.lua")
local radarScan = dofile("src/domain/radar-scan.lua")

local published, timers = {}, {}
local app = App.new({
  radarScan = radarScan,
  shipPosition = { observe = function(x, y, z) return { x = x, y = y, z = z } end },
  scan = function() return true end,
  schedule = function(_, fn) timers[#timers + 1] = fn; return function() end end,
  publish = function(position, contacts, state) published[#published + 1] = { position = position, contacts = contacts, state = state } end,
  publishSystem = function() end,
})

-- Live 2026-12-08: LotJ's radar answer starts with the system's name on its own line.
-- The rows went to CONTACTS and the name stayed alone in the RP LOG.
assert(app.readLine("Newbie Academy") == nil, "no scan asked for: a name is just a line")
assert(app.requestScan("radar", true) == true)
assert(app.readLine("Newbie Academy") == true, "the readout's first line, the system, is part of it")
assert(app.readLine("Ring of Kafrene 5000 5000 5000") == true)
assert(app.readLine("Light Carrack Cruiser 'Training Day' 7000 7000 7000") == true)
assert(app.readLine("Some Other Words") == nil, "after the rows, a bare line is not the header")
assert(app.readLine("Your Coordinates: -50000 50000 -50000") == true)
timers[#timers]()
local last = published[#published]
assert(last.state == "complete" and #last.contacts == 2 and last.position.x == -50000, "the scan completes")
print("PASS: the radar readout's system line leaves the RP LOG with its rows")

assert(app.requestScan("radar", true) == true)
assert(app.readLine("You fail to work the controls properly.") == nil, "a failure stays in the RP LOG")
assert(app.readLine("Newbie Academy") == nil, "after the scan ended, a name is just a line")
print("PASS: only a scan's own first line counts as its header")
