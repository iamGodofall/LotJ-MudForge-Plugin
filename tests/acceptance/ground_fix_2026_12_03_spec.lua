-- Fix batch from the 2026-12-03 live test of the ground deck (one section per
-- item; the cards carry the evidence). Drives the whole plugin on the fake host.
local fake_host = dofile("tests/support/fake_host.lua")
local D = "lotj-deck"

local function view(host) return host.last(D, "view").view end
local function key(host, id)
  for _, k in ipairs(view(host).keys) do if k.id == id then return k end end
end

do -- 1 · DECK-8: the SIT/REST key follows LotJ's posture lines
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  local steps = {
    { "You sit down.", "STAND" }, { "You wake and climb quickly to your feet.", "SIT/REST" },
    { "You sprawl out haphazardly.", "STAND" }, { "You close your eyes and drift into slumber.", "WAKE" },
    { "You gather yourself and stand up.", "SIT/REST" }, { "You lie back and sprawl out to rest.", "STAND" },
    { "You slump over and fall dead asleep.", "WAKE" }, { "You move quickly to your feet.", "SIT/REST" },
    { "If you want to go to sleep, try laying down first.", "SIT/REST" },
  }
  for _, step in ipairs(steps) do
    host.line(step[1])
    assert(key(host, "rest").label == step[2], step[1] .. " -> " .. key(host, "rest").label)
  end
  print("PASS: 1 · the SIT/REST key follows LotJ's posture lines")
end

do -- 3 · ROOM-02: a second room with the same name (text before Room.Info, as live)
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  local function walk(vnum, text, exits)
    for _, line in ipairs(text) do host.line(line) end
    host.gmcp("Room.Info", { vnum = vnum, name = "Shadowhaven Hotel Lobby", exits = exits })
  end
  walk(100, { "Shadowhaven Hotel Lobby", "Plush carpet leads to the front desk.", "Obvious exits:",
    "West  - Shadowhaven Hotel Lobby", "A hotel clerk is standing here.", "Health: 100%  Movement: 100%" }, { "west" })
  walk(101, { "Shadowhaven Hotel Lobby", "Tall windows look over the street.", "Obvious exits:",
    "East  - Shadowhaven Hotel Lobby", "A bellhop is standing here.", "Health: 100%  Movement: 100%" }, { "east" })
  local room = view(host).room
  assert(room.description[1] == "Tall windows look over the street.", "description kept: " .. tostring(room.description[1]))
  assert(room.entities[1] == "A bellhop is standing here.", "HERE list kept")
  assert(room.exits[1].dir == "east" and room.exits[1].name == "Shadowhaven Hotel Lobby", "exit named")
  walk(100, { "Shadowhaven Hotel Lobby", "Plush carpet leads to the front desk.", "Obvious exits:",
    "West  - Shadowhaven Hotel Lobby", "A hotel clerk is standing here.", "Health: 100%  Movement: 100%" }, { "west" })
  room = view(host).room
  assert(room.description[1] == "Plush carpet leads to the front desk." and room.entities[1] == "A hotel clerk is standing here.")
  assert(room.exits[1].name == "Shadowhaven Hotel Lobby")
  print("PASS: 3 · walking into a room of the same name keeps its description, HERE list and exits")
end
