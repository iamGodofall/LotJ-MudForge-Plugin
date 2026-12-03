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

local function prefills(host)
  local out = {}
  for _, m in ipairs(host.messages[D] or {}) do if m.event == "prefill" then out[#out + 1] = m.text end end
  return out
end
local function prompted(host)
  local out = {}
  for _, call in ipairs(host.calls) do if call[1] == "focusPrompt" and call[2] then out[#out + 1] = call[2] end end
  return out
end

do -- 2 · ROOM-02 on the deck: a HERE row's menu choice prefills the deck CMD line
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.gmcp("Room.Info", { vnum = 8, name = "Cantina", exits = { "north" } })
  for _, line in ipairs({ "Cantina", "Smoke hangs over the bar.", "Exits: north.", "A Bith musician is standing here.",
    "<20hp 10bp 20mv>" }) do host.line(line) end
  local room = view(host).room
  assert(room.entities[1] == "A Bith musician is standing here." and #room.actions == 6, "the deck has the menu's actions")
  local menuselect = assert(host.events[D].menuselect, "the deck answers its menu")
  menuselect({ id = "consider:1" })
  assert(prefills(host)[1] == "consider ", "prefilled in the deck CMD line")
  assert(#prompted(host) == 0 and #host.sends == 0, "not MudForge's hidden prompt, nothing sent")
  menuselect({ id = "consider:9" }); menuselect(nil)
  assert(#prefills(host) == 1)
  print("PASS: 2 · a deck HERE row's menu choice prefills the deck CMD line")
end

do -- 8 · UTIL-07: /lotj-paste prefills the deck CMD line while the deck is on, MudForge's prompt when it is off
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.commands["lotj-paste"]("plain hello")
  assert(prefills(host)[1] == "hello" and #prompted(host) == 0, "deck on: the deck CMD line")
  host.commands["lotj-layout"]("off")
  host.commands["lotj-paste"]("plain again")
  assert(prompted(host)[1] == "again" and #prefills(host) == 1, "deck off: MudForge's own prompt")
  print("PASS: 8 · /lotj-paste fills the command line the player sees")
end

do -- 4 · ROOM-04: a refused move reaches the deck's room card, with no new terminal line
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.gmcp("Room.Info", { vnum = 8, name = "Cantina", exits = { "north" } })
  local prints = host.count("print")
  host.line("Alas, you cannot go that way.")
  local effect = view(host).room.effect
  assert(effect and effect.kind == "invalidMove" and effect.seq == 1 and effect.reason == "Alas, you cannot go that way.")
  assert(host.count("print") == prints, "nothing printed")
  host.line("Alas, you cannot go that way.")
  assert(view(host).room.effect.seq == 2, "each refusal jolts again")
  print("PASS: 4 · a refused move jolts the deck's ROOM column")
end

do -- 5 · DECK-11: LOOKING AT yourself shows your name and no SAYTO/TELL/GIVE; an item has none either
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.gmcp("Char.Info", { name = "Kessa" })
  host.env.onSend("s1", "look self")
  host.line("A tall Twi'lek."); host.line("You are in perfect health."); host.line("<20hp 10bp 20mv>")
  local v = view(host)
  assert(v.look.name == "Kessa" and #v.lookKeys == 0, "yourself: your name, no keys")
  host.env.onSend("s1", "look Ruhn")
  host.line("A Rodian."); host.line("Ruhn is in perfect health."); host.line("Ruhn is using:")
  host.line("<worn on hands>   Bare"); host.line("<held>   a hydrospanner"); host.line("<20hp 10bp 20mv>")
  v = view(host)
  assert(#v.lookKeys == 3 and #v.look.parts.worn == 1 and v.look.parts.worn[1].item == "a hydrospanner")
  host.env.onSend("s1", "look datapad")
  host.line("A battered datapad."); host.line("<20hp 10bp 20mv>")
  assert(#view(host).lookKeys == 0, "an item: no keys")
  print("PASS: 5 · LOOKING AT: your name for yourself, keys only for another person, no Bare slots")
end
