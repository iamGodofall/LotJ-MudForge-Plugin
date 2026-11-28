-- NAV-07 acceptance: chaff state on the ship HUD (navigation cockpit) with a visual effect.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
host.post("lotj-scrapper-cockpit", "ready", {})
host.line("A burst of chaff is released from the ship.")
assert(host.last("lotj-scrapper-cockpit", "flight").chaff == true, "chaff ativo")
host.line("The chaff has cleared, leaving the ship vulnerable again.")
assert(host.last("lotj-scrapper-cockpit", "flight").chaff == false, "chaff dissipado")
assert(host.widgets["lotj-scrapper-cockpit"].properties.content:find(".badge.chaff", 1, true), "efeito visual")
print("PASS: NAV-07 chaff badge on and off")
