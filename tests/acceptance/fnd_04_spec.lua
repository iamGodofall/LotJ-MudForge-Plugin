-- FND-04 acceptance: Ship and Galaxy are requested with Core.Supports.Set,
-- once per connection, checked against the recording host stub.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
host.env.onConnect(host.session.id)
host.env.onConnect(host.session.id)
assert(#host.gmcpSent == 1, "1 send per connection")
assert(host.gmcpSent[1][1] == "Core.Supports.Set" and host.gmcpSent[1][2]:find('"Ship 1"', 1, true)
  and host.gmcpSent[1][2]:find('"Galaxy 1"', 1, true))
print("PASS: FND-04 Core.Supports.Set once per connection")
