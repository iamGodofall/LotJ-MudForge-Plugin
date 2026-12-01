-- Plugin Studio bundles (scripts/dev/bundle_part.py): each part as one
-- plugin.lua runs in a MudForge-like host on its own, with Studio's
-- stand-in GMCP field names and LotJ's.
local fake_host = dofile("tests/support/fake_host.lua")
local load_env = dofile("tests/support/load_env.lua")

local function bundle(part)
  local out = "scratch/studio/spec-" .. part .. ".lua"
  os.remove(out)
  for _, python in ipairs({ "python3", "python" }) do
    local pipe = io.popen(python .. " scripts/dev/bundle_part.py " .. part .. " --out " .. out .. " 2>&1")
    pipe:read("*a")
    pipe:close()
    local file = io.open(out)
    if file then file:close(); return out end
  end
  error("could not run scripts/dev/bundle_part.py")
end

for _, part in ipairs({ "left", "log", "command", "full" }) do
  local host = fake_host.new()
  load_env(bundle(part), host.env)()
  assert(host.env.plugin.name == "LOTJ Deck · " .. part)
  host.env.init()
  local id = part == "full" and "lotj-deck" or "lotj-part-" .. part
  assert(host.widgets[id] and host.widgets[id].visible ~= false, part .. " is on screen")
  if part ~= "full" then assert(host.widgets["lotj-deck"].visible == false and not host.widgets["lotj-part-top"], "only that part") end
  host.post(id, "ready", {})
  host.gmcp("Char.Vitals", { hp = 412, maxhp = 640, mv = 301, maxmv = 320 })
  assert(host.last(id, "view").view.top.items[1].label == "HP 412/640", "Studio's field names")
  host.gmcp("Char.Vitals", { hp = 10, maxHp = 20 })
  assert(host.last(id, "view").view.top.items[1].label == "HP 10/20", "LotJ's field names")
  host.gmcp("Char.Vitals", "junk")
  host.gmcp("Ship.Info", { hull = 5, maxHull = 10, piloting = true, speed = 1, maxSpeed = 4 })
  assert(host.last(id, "view").view.place == "ship")
  host.gmcp("Char.Enemy", { name = "a droid", percent = 50 })
  host.gmcp("Room.Info", { vnum = 1, name = "Hall | Spaceport", exits = { north = 2 } })
  host.gmcp("Room.Info", "junk")
  assert(host.last(id, "view").view.room.exits[1].label == "N")
  host.env.onLine(host.session.id, "A line.", "A line.")
  host.fireTimers()
end
print("PASS: every Studio bundle runs its part alone, fed by Studio's and LotJ's GMCP")
