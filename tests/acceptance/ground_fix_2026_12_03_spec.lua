-- Fix batch from the 2026-12-03 live test of the ground deck (one section per
-- item; the cards carry the evidence). Drives the whole plugin on the fake host.
local fake_host = dofile("tests/support/fake_host.lua")
local D = "lotj-deck"

local function view(host) return host.last(D, "view").view end
local function key(host, id)
  for _, k in ipairs(view(host).keys) do if k.id == id then return k end end
end

do -- 1 · DECK-8: the REST/WAKE key follows LotJ's posture lines
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  local steps = {
    { "You sit down.", "REST" }, { "You wake and climb quickly to your feet.", "REST" },
    { "You sprawl out haphazardly.", "WAKE" }, { "You close your eyes and drift into slumber.", "WAKE" },
    { "You gather yourself and stand up.", "REST" }, { "You lie back and sprawl out to rest.", "WAKE" },
    { "You slump over and fall dead asleep.", "WAKE" }, { "You move quickly to your feet.", "REST" },
    { "If you want to go to sleep, try laying down first.", "REST" },
  }
  for _, step in ipairs(steps) do
    host.line(step[1])
    assert(key(host, "rest").label == step[2], step[1] .. " -> " .. key(host, "rest").label)
  end
  print("PASS: 1 · the REST/WAKE key follows LotJ's posture lines")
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
  assert(room.entities[1] == "A Bith musician is standing here." and #room.actions == 9, "the deck has the menu's actions")
  local menuselect = assert(host.events[D].menuselect, "the deck answers its menu")
  menuselect({ id = "consider:1" })
  assert(prefills(host)[1] == "consider ", "prefilled in the deck CMD line")
  assert(#prompted(host) == 0 and #host.sends == 0, "not MudForge's hidden prompt, nothing sent")
  menuselect({ id = "consider:9" }); menuselect(nil)
  assert(#prefills(host) == 1)
  -- UI-09: the MORE ▾ key's menu answers "key:<id>" (a menu move to the same command).
  menuselect({ id = "key:save" })
  assert(host.executed[#host.executed] == "save", "SAVE from the MORE menu runs as typed")
  local ran = #host.executed
  menuselect({ id = "key:quit" }); menuselect({ id = "key:nope" }); menuselect({ id = "contact:face:1" })
  assert(#prefills(host) == 1 and #host.executed == ran, "QUIT off a hotel, an unknown key or a contact off the helm: nothing")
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
  host.fireTimers() -- after MudForge clears its prompt (re-test 2026-12-03)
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

do -- 6 · QA-05: CM toggles the Comms Hub, placed inside the window away from its key; ✕ closes it
  local host = fake_host.new({ window = { width = 1072, height = 837 } })
  host.loadPlugin()
  host.post(D, "ready", {})
  local C = "lotj-comms"
  local deckRules = dofile("src/domain/deck.lua")
  local want = deckRules.padPlace(host.window, { width = 360, height = 420 }, deckRules.INSET)
  -- UI-16: a pad opens inside the deck page at the rect the open message carries.
  local function lastOpen(id)
    local list = host.messages[D] or {}
    for i = #list, 1, -1 do
      local m = list[i]
      if m.event == "pad" and m.op == "open" and m.pad == id then return m.rect end
    end
  end
  assert(host.widgets[C].visible == false)
  host.post(D, "dock", { id = "comms" })
  assert(host.widgets[C].visible == true, "CM opens it")
  local at = lastOpen(C)
  assert(at.x == want.x and at.y == want.y, "placed inside the window: " .. at.x .. "," .. at.y)
  local h = at.h
  assert(at.w == want.width and h == want.height)
  assert(at.y + h <= host.window.height - deckRules.INSET - deckRules.PAD_BOTTOM, "clear of the CM key's bar")
  host.post(D, "dock", { id = "comms" })
  assert(host.widgets[C].visible == false, "a second CM closes it")
  host.post(D, "dock", { id = "comms" })
  assert(host.widgets[C].visible == true)
  host.events[C].luamsg({ event = "close", data = {} })
  assert(host.widgets[C].visible == false, "✕ closes it")
  -- Navigation (NAV station key) has the same strip: ✕ closes it, and it opens inside the window.
  local N = "lotj-navigation"
  host.post(D, "station", { id = "nav" })
  assert(host.widgets[N].visible == true)
  local nav = lastOpen(N)
  local nw, nh = nav and nav.w, nav and nav.h
  assert(nav and nw and nav.x + nw <= host.window.width and nav.y + nh <= host.window.height - deckRules.INSET - deckRules.PAD_BOTTOM,
    "navigation opens inside the window")
  host.events[N].luamsg({ event = "close", data = {} })
  assert(host.widgets[N].visible == false, "✕ closes navigation")
  print("PASS: 6 · CM toggles the Comms Hub inside the window, clear of its key; ✕ closes the bare pads")
end

do -- 7 · ONB-04 in the deck RP LOG: a changes / datanet line is a link that sends the same command
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.gmcp("Char.Vitals", { hp = 1 })
  host.line("( 2952) Fixed hyperdrive on Kuat by Admin")
  local link = host.last(D, "link")
  assert(link and link.commands[1] == "changes 2952" and type(link.id) == "number", "the RP LOG row is tagged as a link")
  host.post(D, "follow", { id = link.id })
  assert(host.executed[#host.executed] == "changes 2952", "a click runs the same command, echoed: " .. tostring(host.executed[#host.executed]))
  host.line('Visit haven:/news/ and "Old Net":/a/')
  link = host.last(D, "link")
  assert(#link.commands == 2)
  host.events[D].menuselect({ id = "link:" .. link.id .. ":2" })
  assert(host.executed[#host.executed] == 'datanet "Old Net":/a/', "several: the menu's choice")
  local count = #host.executed
  host.post(D, "follow", { id = 999 })
  host.events[D].menuselect({ id = "link:x:1" })
  assert(#host.executed == count, "only a link's own commands")
  print("PASS: 7 · changes and datanet lines are links in the deck RP LOG")
end

do -- 9 · MUDFORGE → DECK: the shown deck page reloads; its ready replays the RP LOG scrollback
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.gmcp("Char.Vitals", { hp = 1 })
  host.line("Earlier line one."); host.line("Earlier line two.")
  host.fireTimers()
  host.commands["lotj-layout"]("off")
  host.line("While MudForge's layout was on.")
  host.fireTimers()
  host.commands["lotj-layout"]("full")
  host.messages[D] = {} -- the page reloads when shown: anything posted before it loaded is lost
  host.post(D, "ready", {})
  local reset = host.last(D, "term.reset")
  assert(reset, "the reloaded page gets the scrollback")
  local texts = {}
  for _, entry in ipairs(reset.lines) do texts[#texts + 1] = entry.text end
  local all = table.concat(texts, "|")
  assert(all:find("Earlier line one.", 1, true) and all:find("While MudForge's layout was on.", 1, true), all)
  print("PASS: 9 · coming back to the deck replays the RP LOG")
end

do -- 10 · slash commands echo once in the RP LOG, from the deck bar or from MudForge's own prompt
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.gmcp("Char.Vitals", { hp = 1 })
  local function echoes()
    local out = {}
    for _, m in ipairs(host.messages[D] or {}) do
      if m.event == "term.lines" then
        for _, entry in ipairs(m.lines) do if entry.kind == "echo" then out[#out + 1] = entry.text end end
      end
    end
    return out
  end
  -- The deck bar: submit echoes, then MudForge runs the plugin command (executeCommand).
  host.post(D, "command", { text = '/cgradient "Hello there" #ff0000 #0000ff' })
  host.commands["cgradient"]('"Hello there" #ff0000 #0000ff')
  host.fireTimers()
  assert(#echoes() == 1 and echoes()[1] == '/cgradient "Hello there" #ff0000 #0000ff', "deck bar: one echo")
  -- MudForge's own prompt: only the plugin command runs.
  host.commands["lotj-paste"]("escape &Rred")
  host.fireTimers()
  local list = echoes()
  assert(#list == 2 and list[2] == "/lotj-paste escape &Rred", tostring(list[2]))
  print("PASS: 10 · slash commands echo once, wherever they were typed")
end

do -- 10b · the deck bar, in MudForge's order (live 2026-12-03, reported by the main session):
  -- /cgradient (sends colorcheck) and /lotj-paste (prefills) lost their echo
  -- while usage errors, /gradient, look and lotj-set kept it.
  local host = fake_host.new({ runCommands = true })
  host.loadPlugin()
  host.post(D, "ready", {})
  host.gmcp("Char.Vitals", { hp = 1 })
  local function rows()
    local out = {}
    for _, m in ipairs(host.messages[D] or {}) do
      if m.event == "term.reset" then out = {} end
      if m.event == "term.lines" or m.event == "term.reset" then
        for _, entry in ipairs(m.lines) do out[#out + 1] = (entry.kind or "game") .. ":" .. entry.text end
      end
      if m.event == "term.retract" then
        for _, id in ipairs(m.ids) do out[#out + 1] = "retract:" .. tostring(id) end
      end
    end
    return out
  end
  local typed = {
    { '/cgradient "Hello there" #ff0000 #0000ff', "Hello there" },
    { "/lotj-paste escape Hello &Rred", nil },
    { '/gradient "Hello there" #ff0000 #0000ff', "Huh?" },
    { "/gradient Hello there", nil },
    { "look", "A plain room." },
  }
  for _, step in ipairs(typed) do
    local before = #rows()
    host.post(D, "command", { text = step[1] })
    if step[2] then host.line(step[2]) end
    host.fireTimers()
    local after = rows()
    local echoes = 0
    for index = before + 1, #after do
      if after[index] == "echo:" .. step[1] then echoes = echoes + 1 end
      assert(not after[index]:match("^retract:"), step[1] .. ": nothing is taken back")
    end
    assert(echoes == 1, step[1] .. ": one echo, got " .. echoes .. " in " .. table.concat(after, " | ", before + 1))
  end
  assert(host.last(D, "prefill").text:match("Hello"), "lotj-paste fills the deck bar")
  -- lotj-debug echo: the echoes Lua holds, so a live test tells whether the page lost one.
  local from = #host.calls
  host.commands["lotj-debug"]("echo")
  local said = {}
  for index = from + 1, #host.calls do
    if host.calls[index][1] == "print" then said[#said + 1] = tostring(host.calls[index][2]) end
  end
  said = table.concat(said, " | ")
  assert(said:find('/cgradient "Hello there" #ff0000 #0000ff', 1, true) and said:find("/lotj-paste escape Hello &Rred", 1, true), said)
  print("PASS: 10b · deck-bar slash commands echo once, whatever they send or prefill")
end

do -- live re-test 2026-12-03: after a reload, `look` in a room with no Room.Info moves the card to it
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.gmcp("Room.Info", { vnum = 540, name = "Entering The Newbie Academy", planet = "Ring of Kafrene", exits = { north = 0, south = 0 } })
  host.env.onSend(host.session.id, "look")
  for _, line in ipairs({ "TRAINING: Basic Commands  ", "LOOK lets you see the room you are in.", "Obvious exits:",
    "North - Newbie Arrival Port | Ring of Kafrene ", "South - Entering The Newbie Academy", "Health: 100%  Movement: 100%" }) do host.line(line) end
  local room = view(host).room
  assert(room.name == "TRAINING: Basic Commands" and room.mapless == true, tostring(room.name))
  assert(#room.exits == 2, "its exits from the text")
  print("PASS: a look names a room with no Room.Info, and the map says it has no data")
end
