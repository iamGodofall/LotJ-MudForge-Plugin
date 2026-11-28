-- GMCP negotiation (src/application/gmcp-support.lua, FND-04).
local Support = dofile("src/application/gmcp-support.lua")

local sent, online = {}, true
local support = Support.new({ sendGMCP = function(package, payload)
  sent[#sent + 1] = { package, payload }
  return online
end })
assert(Support.PAYLOAD == '["Ship 1", "Galaxy 1"]')
assert(support.connected("s1") == true and sent[1][1] == "Core.Supports.Set" and sent[1][2] == Support.PAYLOAD)
assert(support.connected("s1") == false and #sent == 1, "once per connection")
assert(support.connected(nil) == false and #sent == 1)
support.disconnected()
online = false
assert(support.connected("s1") == false and #sent == 2, "a reconnect asks again; a failed send reports false")
assert(support.connected("s2") == false and #sent == 3, "another session asks for itself")
print("PASS: Core.Supports.Set once per connection")
