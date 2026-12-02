-- NAV-06 acceptance: launch shows System, leaving the ship shows Map; switchable.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
host.post("lotj-navigation", "ready", {})
host.line("The ship leaves the platform far behind as it flies into space.")
assert(host.last("lotj-navigation", "tab").name == "system")
host.line("You exit the ship.")
assert(host.last("lotj-navigation", "tab").name == "map")
host.commands["lotj-set"]("auto_tabs off")
local function tabs()
  local count = 0
  for _, message in ipairs(host.messages["lotj-navigation"]) do
    if message.event == "tab" then count = count + 1 end
  end
  return count
end
local before = tabs()
host.line("The ship leaves the platform far behind as it flies into space.")
assert(tabs() == before, "can be turned off")
print("PASS: NAV-06 tab follows launch and exit, switchable")
