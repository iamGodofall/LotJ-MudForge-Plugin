-- UTIL-09 acceptance: an optional gag for blank lines, switched in settings.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
local gag
for _, trigger in ipairs(host.triggers) do
  if trigger.pattern == [[^\s*$]] then gag = trigger end
end
assert(gag and gag.options.omitFromOutput == true and gag.enabled == false, "gag opcional, desligado por padrão")
host.commands["lotj-set"]("gag_blanklines on")
assert(gag.enabled == true, "em settings")
print("PASS: UTIL-09 blank-line gag through lotj-set")
