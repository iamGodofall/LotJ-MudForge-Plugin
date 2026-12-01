-- Fixed deck rules (src/domain/deck.lua).
local deck = dofile("src/domain/deck.lua")

-- Context: ground by default, ship when aboard, combat with an opponent.
local now = deck.context()
assert(now.place == "ground" and not now.space and not now.piloting and not now.combat)
now = deck.context({ ship = { aboard = true, piloting = true, space = false }, enemy = { name = "x" } })
assert(now.place == "ship" and now.piloting and not now.space and now.combat)

-- Quick keys follow the context; keys that cannot work now are dark, never removed.
local keys = deck.quickKeys(deck.context())
assert(#keys == 5 and keys[1].id == "look" and keys[1].dark == false)
local docked = deck.context({ ship = { aboard = true, piloting = true, space = false } })
keys = deck.quickKeys(docked)
assert(#keys == 6 and keys[1].id == "radar")
local byId = {}
for _, key in ipairs(keys) do byId[key.id] = key end
assert(byId.launch.dark == false and byId.land.dark == true and byId.autopilot.dark == false)
local flying = deck.context({ ship = { aboard = true, piloting = true, space = true } })
assert(deck.command(flying, "land") == "land" and deck.command(flying, "launch") == nil, "launch only while docked")
assert(deck.command(flying, "radar") == "radar" and deck.command(flying, "nope") == nil)
local passenger = deck.context({ ship = { aboard = true, piloting = false, space = true } })
assert(deck.command(passenger, "autopilot") == nil and deck.command(passenger, "land") == "land")
assert(deck.quickKeys({ place = "elsewhere" })[1].id == "look", "unknown place falls back to ground keys")

-- Status lights: lit only from data.
local lights = deck.lights()
for _, light in ipairs(lights) do assert(light.on == false, light.id) end
lights = deck.lights({
  shipHud = { gauges = { { pct = 40 }, { pct = 30 } } },
  flight = { hyperReady = true, chaff = true }, target = { status = "sent" },
})
for _, light in ipairs(lights) do assert(light.on == true, light.id) end
lights = deck.lights({ shipHud = { gauges = { { pct = 0 }, { text = "N/A" } } } })
assert(lights[1].on == false and lights[2].on == false)

-- Vitals line.
assert(#deck.vitals() == 0)
local lines = deck.vitals({ hp = { text = "1600/1600" }, move = { text = "979/1000" }, force = { text = "" } },
  { gauges = { { label = "SH", text = "40/100" }, { label = "HL", text = "N/A" } }, speed = "Sp: 120/200" })
assert(lines[1] == "HP 1600/1600   MV 979/1000", lines[1])
assert(lines[2] == "SHIP · SH 40/100 · Sp: 120/200", lines[2])
assert(#deck.vitals({ hp = { text = "" } }, { gauges = {}, speed = "Sp: N/A" }) == 0)
assert(deck.vitals({ force = { text = "5/10" } })[1] == "FORCE 5/10")

-- Channels.
assert(deck.channel("ooc") == "ooc" and deck.channel("broadcast") == "all" and deck.channel(nil) == "all")
print("PASS: deck context, quick keys, lights, vitals and channels")
