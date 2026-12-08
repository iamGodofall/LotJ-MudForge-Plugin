-- GMCP adapter (src/adapters/gmcp/gmcp-bridge.lua): PERF-02, every listener of
-- one packet runs inside around(fn), so the deck can publish one view per packet.
local bridge = dofile("src/adapters/gmcp/gmcp-bridge.lua")
local listeners, log = {}, {}
local events = { publish = function(name, data) log[#log + 1] = name .. ":" .. tostring(data) end }
bridge.install(function(package, fn) listeners[package] = fn end, events, { "Ship.Info" },
  function(fn) log[#log + 1] = "begin"; fn(); log[#log + 1] = "end" end)
listeners["Ship.Info"](7)
assert(table.concat(log, ",") == "begin,gmcp:Ship.Info:7,end", table.concat(log, ","))
log = {}
bridge.install(function(package, fn) listeners[package] = fn end, events, { "Char.Info" })
listeners["Char.Info"](1)
assert(table.concat(log, ",") == "gmcp:Char.Info:1", "no around: publish directly")
print("PASS: around wraps each packet")
