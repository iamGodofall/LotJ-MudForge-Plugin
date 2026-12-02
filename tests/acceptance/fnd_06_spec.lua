-- FND-06 acceptance: settings go through a storage port (loadTable/saveTable
-- in the world's default scope, never "global"), and load/save round-trips.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
host.commands["lotj-set"]("auto_radar off")
for _, call in ipairs(host.calls) do
  if call[1] == "saveTable" or call[1] == "loadTable" then
    -- lotj-settings, or another per-world table such as lotj-galaxy-markers (GAL-01).
    assert(tostring(call[2]):find("^lotj%-") and call[4] == nil and (call[1] == "saveTable" or call[3] == nil), "no global data")
  end
end
local next = fake_host.new({ tables = host.tables })
next.loadPlugin()
next.commands["lotj-set"]("")
local found
for _, call in ipairs(next.calls) do
  if call[1] == "print" and call[2] == "LOTJ auto_radar=off · radar by itself after a launch or hyperjump" then found = true end
end
assert(found, "load/save testados")
print("PASS: FND-06 per-world settings through the storage port")
