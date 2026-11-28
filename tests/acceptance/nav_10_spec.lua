-- NAV-10 acceptance: the flight keys (launch, land, course, calculate, hyper)
-- come from the help syntax and their preconditions from Ship.Info.piloting.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
local catalog = host.env.loadModule("src/domain/console-catalog.lua")
local function index(station, label)
  for i, key in ipairs(catalog.keys[station]) do
    if key.label == label then return i end
  end
end
for _, item in ipairs({ { "pilot", "LAUNCH" }, { "pilot", "LAND" }, { "pilot", "COURSE" }, { "nav", "CALCULATE" } }) do
  assert(index(item[1], item[2]), "só comandos com fonte: " .. item[2])
end
host.post("lotj-station-console", "ready", {})
host.gmcp("Ship.Info", { hull = 1 })
host.post("lotj-station-console", "press", { id = "pilot", index = index("pilot", "LAUNCH"), variant = 1, values = {} })
assert(#host.sends == 0, "pré-condição: launch só no assento do piloto")
host.gmcp("Ship.Info", { piloting = true, posX = 1, posY = 2, posZ = 3 })
host.post("lotj-station-console", "press", { id = "pilot", index = index("pilot", "LAND"), variant = 1, values = {} })
assert(#host.sends == 1, "no espaço, LAND envia")
host.post("lotj-scrapper-cockpit", "ready", {})
host.line("[Status]: Hyperspace calculations have been completed.")
host.post("lotj-scrapper-cockpit", "hyper", {})
assert(host.sends[#host.sends] == "hyper", "hyper só depois do cálculo")
print("PASS: NAV-10 flight keys gated by Ship.Info")
