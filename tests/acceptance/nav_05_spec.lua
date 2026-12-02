-- NAV-05 acceptance: hyperReady comes from the calculation line; the Hyper
-- key is enabled with an effect and sends `hyper`.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
host.post("lotj-navigation", "ready", {})
host.line("[Status]: Hyperspace calculations have been completed.")
assert(host.last("lotj-navigation", "flight").hyperReady == true, "estado hyperReady")
host.post("lotj-navigation", "hyper", {})
assert(host.sends[#host.sends] == "hyper", "a click sends `hyper`")
local html = host.widgets["lotj-navigation"].properties.content
assert(html:find('id="hyper"', 1, true) and html:find(".tool.ready", 1, true), "a Hyper button with an effect")
print("PASS: NAV-05 HYPER arms on the calculation line and sends hyper")
