-- Application event bus (src/application/event-bus.lua, FND-03).
local bus = dofile("src/application/event-bus.lua")

local reports, seen = {}, {}
local events = bus.new({ report = function(name, message) reports[#reports + 1] = { name, message } end })
assert(events.publish("nobody", 1) == true, "no subscribers")
local stop = events.subscribe("line", function(a, b) seen[#seen + 1] = "first " .. a .. b end)
events.subscribe("line", function() error("boom") end)
events.subscribe("line", function(a) seen[#seen + 1] = "third " .. a; return false end)
assert(events.publish("line", "x", "y") == false, "a false result consumes the event")
assert(seen[1] == "first xy" and seen[2] == "third x", "order kept; an error does not stop the rest")
assert(#reports == 1 and reports[1][1] == "line" and reports[1][2]:find("boom"))
stop()
stop()
seen = {}
events.publish("line", "z", "")
assert(#seen == 1 and seen[1] == "third z", "unsubscribed")
-- A subscriber that unsubscribes while running does not skip the next one.
local quiet = bus.new()
local order, unsub = {}, nil
unsub = quiet.subscribe("e", function() order[#order + 1] = 1; unsub() end)
quiet.subscribe("e", function() order[#order + 1] = 2 end)
quiet.subscribe("e", function() error("silent") end)
assert(quiet.publish("e") == true and order[1] == 1 and order[2] == 2)
assert(not pcall(quiet.subscribe, "e", "not a function"))
print("PASS: event bus delivers in order, isolates errors and unsubscribes")
