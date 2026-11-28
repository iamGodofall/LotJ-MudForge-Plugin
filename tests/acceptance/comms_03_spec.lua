-- COMMS-03 acceptance: unread per channel with a badge pulse, Alt+1..0 tab
-- keys, and no extra line in the terminal.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new({ tables = { ["lotj-settings"] = { chat_tab_keys = true } } })
host.loadPlugin()
local html = host.widgets["lotj-comms-hub"].properties.content
assert(html:find("pulse-a", 1, true) and html:find("unread-badge", 1, true), "não lidos por canal com pulso")
local prints = 0
for _, call in ipairs(host.calls) do prints = prints + ((call[1] == "print") and 1 or 0) end
host.press("Alt+7")
local last = host.messages["lotj-comms-hub"][#host.messages["lotj-comms-hub"]]
assert(last.event == "selectTab" and last.index == 7 and host.widgets["lotj-comms-hub"].visible)
host.press("Alt+0")
assert(host.messages["lotj-comms-hub"][#host.messages["lotj-comms-hub"]].index == 10)
local after = 0
for _, call in ipairs(host.calls) do after = after + ((call[1] == "print") and 1 or 0) end
assert(after == prints and #host.sends == 0, "sem linha extra no terminal")
print("PASS: COMMS-03 Alt+1..0 tabs and pulsing unread badges")
