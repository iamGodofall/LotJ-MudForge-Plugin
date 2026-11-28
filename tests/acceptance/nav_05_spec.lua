-- NAV-05 acceptance: hyperReady comes from the calculation line; the Hyper
-- key is enabled with an effect and sends `hyper`.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
host.post("lotj-scrapper-cockpit", "ready", {})
host.line("[Status]: Hyperspace calculations have been completed.")
assert(host.last("lotj-scrapper-cockpit", "flight").hyperReady == true, "estado hyperReady")
host.post("lotj-scrapper-cockpit", "hyper", {})
assert(host.sends[#host.sends] == "hyper", "clique envia `hyper`")
local html = host.widgets["lotj-scrapper-cockpit"].properties.content
assert(html:find('id="hyper"', 1, true) and html:find(".tool.ready", 1, true), "botão Hyper com efeito")
print("PASS: NAV-05 HYPER arms on the calculation line and sends hyper")
