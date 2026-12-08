-- Fixed deck rules (src/domain/deck.lua), FIG-03 full screen.
local deck = dofile("src/domain/deck.lua")

-- Context: ground by default, the helm screen aboard a ship, combat with an opponent.
local ground = deck.context()
assert(ground.place == "ground" and not ground.space and not ground.piloting and not ground.combat)
local docked = deck.context({ ship = { aboard = true, piloting = true, space = false }, enemy = { name = "x" } })
assert(docked.place == "ship" and docked.piloting and not docked.space and docked.combat)
local flying = deck.context({ ship = { aboard = true, piloting = true, space = true } })
local passenger = deck.context({ ship = { aboard = true, piloting = false, space = true } })

-- Left panel keys: ground ACTIONS, helm pilot keys; only keys usable now are listed.
local function ids(list)
  local out = {}
  for i, key in ipairs(list) do out[i] = key.id end
  return table.concat(out, " ")
end
local keys = deck.keys(ground)
-- UI-09: rare commands without an object sit in one MORE ▾ key's menu; FOLLOW
-- moved to the HERE rows' menu and SCAN to each exit's PEEK.
local function menuIds(key) local out = {}; for i, item in ipairs(key.menu or {}) do out[i] = item.id end; return table.concat(out, " ") end
assert(ids(keys) == "search rest hail more" and keys[4].label == "MORE ▾" and keys[1].dark == nil, ids(keys))
assert(menuIds(keys[4]) == "save research bank locker quit" and keys[4].menu[2].label == "RESEARCH ▸" and keys[4].menu[5].color == "red")
assert(deck.press(ground, "more") == nil and deck.press(ground, "bank").send == "bank list", "a menu item presses like its key")
-- FACE without a name left the pilot keys: the TARGET box and a contact's menu face a ship.
assert(ids(deck.keys(docked)) == "launch course autopilot autotrack more", ids(deck.keys(docked)))
assert(menuIds(deck.keys(docked)[5]) == "aconfig")
assert(ids(deck.keys(flying)) == "land course autopilot autotrack more", "launch only while docked")
assert(ids(deck.keys(passenger)) == "land more" and menuIds(deck.keys(passenger)[2]) == "aconfig", ids(deck.keys(passenger)))
assert(deck.keys(docked)[2].wide == true and deck.keys(docked)[1].hint)
assert(ids(deck.helmKeys(docked)) == "calculate" and ids(deck.helmKeys(passenger)) == "")
assert(ids(deck.radarKeys(docked)) == "radar proximity" and ids(deck.radarKeys(flying)) == "radar proximity chaff")
assert(ids(deck.lookKeys(ground)) == "sayto tell give")
-- The action requirements check: false hides a key; true and "unknown" keep it.
local function deny(set) return function(id) if set[id] then return false end; return id == "follow" and "unknown" or true end end
do -- the top bar adds what the prompt and the comlink tell
  local items = deck.top(deck.context({}), { prompt = { time = "night", tone = "gruff", ambience = "loud", ooc = 4 },
    comm = { channel = "1234", encrypted = true } }).items
  local labels = {}
  for _, item in ipairs(items) do labels[#labels + 1] = item.label; assert(item.tip, item.label) end
  assert(table.concat(labels, ",") == "☾ NIGHT,TONE GRUFF,AMB LOUD,OOC 4,COMM 1234 🔒")
  assert(deck.top(deck.context({}), { prompt = { time = "day" }, comm = { channel = "" } }).items[1].label == "☀ DAY")
  assert(#deck.top(deck.context({}), { comm = { channel = "7" } }).items[1].label == #"COMM 7")
end
do -- HUD-05: language, carry weight, the prompt's comlink, the action timer and mental state, each with a tip
  local function bar(state)
    local labels = {}
    for _, item in ipairs(deck.top(deck.context({}), state).items) do labels[#labels + 1] = item.label; assert(item.tip, item.label) end
    return table.concat(labels, ",")
  end
  assert(bar({ botting = true, prompt = { lang = "Huttese", carry = 14, maxCarry = 600, comm = "42", timer = 3, mind = "You feel great" } })
    == "BOTTING,LANG HUTTESE,CARRY 14/600,COMM 42,WAIT 3,MIND YOU FEEL GREAT")
  local carry = deck.top(deck.context({}), { prompt = { carry = 300, maxCarry = 600 } }).items[1]
  assert(carry.id == "carry" and carry.pct == 50 and carry.color == "amber" and carry.value == "300/600")
  assert(deck.top(deck.context({}), { prompt = { carry = 5, maxCarry = 0 } }).items[1].pct == 0, "no max: an empty bar")
  assert(bar({ prompt = { comm = "42", timer = 0 }, comm = { channel = "1234" } }) == "COMM 1234", "GMCP's comlink wins; no WAIT at 0")
end
local denied = deck.keys(ground, deny({ research = true, bank = true, locker = true, quit = true }))
assert(ids(denied) == "search rest hail more" and menuIds(denied[4]) == "save")
assert(ids(deck.keys(ground, deny({ save = true, research = true, bank = true, locker = true, quit = true }))) == "search rest hail",
  "nothing left in the menu: no MORE key")
-- A contact's menu (UI-09): what names a ship, plus the canopy's contact commands.
local menu = deck.contactMenu(flying, { { id = "dock", label = "DOCK ▸" } })
assert(menuIds({ menu = menu }) == "target face course away jump land hail dock", menuIds({ menu = menu }))
-- Live 2026-12-08: a radar contact had no way to fly to it. LotJ steers only to
-- coordinates (HELP VECTOR: course (x) (y) (z)), so COURSE sends the contact's own.
assert(deck.contact(flying, "course", "Red Five", { x = 100.4, y = -200, z = 299.6 }).send == "course 100 -200 300")
assert(deck.contact(flying, "course", "Red Five") == nil, "no coordinates: no course")
assert(deck.contact(passenger, "course", "Red Five", { x = 1, y = 2, z = 3 }) == nil, "not at the controls")
-- The user (2026-12-08): every command we would type on a contact. HELP HYPERSPACE:
-- "calculate local (x) (y) (z)" jumps in-system, and the navcomputer refuses within
-- 500 units of anything: JUMP prefills a point 600 short of the contact, to edit.
local us = { x = 0, y = 0, z = 0 }
assert(deck.contact(flying, "jump", "Red Five", { x = 1000, y = 0, z = 0 }, us).prefill == "calculate local 400 0 0 ")
assert(deck.contact(flying, "jump", "Red Five", { x = 3, y = 4, z = 0 }, us) == nil, "too close to jump")
assert(deck.contact(flying, "jump", "Red Five", { x = 1000, y = 0, z = 0 }) == nil, "our position unknown")
-- HELP LAND: land <planet> <pad> | land <ship name> <hangar#>.
assert(deck.contact(flying, "land", "Ring of Kafrene").prefill == "land Ring of Kafrene ")
local docked = deck.context({ ship = { aboard = true, piloting = true, space = false } })
assert(menuIds({ menu = deck.contactMenu(docked) }) == "target hail", "on the pad: nothing to steer to")
assert(deck.contact(flying, "target", "Red Five").send == "target Red Five")
assert(deck.contact(flying, "face", "Red Five").send == "face Red Five")
assert(deck.contact(flying, "away", "Red Five").send == "course away Red Five")
assert(deck.contact(flying, "hail", "Red Five").prefill == "hail Red Five ")
assert(deck.contact(flying, "dock", "Red Five") == nil, "the canopy's own items are the cockpit's to answer")
assert(deck.contact(flying, "face", "x;quit") == nil and deck.contact(flying, "face", nil) == nil)
assert(menuIds({ menu = deck.contactMenu(passenger) }) == "target hail", "not at the controls: no FACE or COURSE")
-- DECK-26: one REST/WAKE toggle. REST while up, WAKE (lit) while resting or asleep;
-- it keeps its slot and its blue cap, so the colour-sorted grid never moves.
local function restKey(position)
  for _, key in ipairs(deck.keys(deck.context({ position = position }))) do if key.id == "rest" then return key end end
end
for _, position in ipairs({ "standing", "sitting", "resting", "sleeping" }) do
  local list = deck.keys(deck.context({ position = position }))
  assert(ids(list) == ids(keys), position)
  for i, key in ipairs(list) do assert(key.color == keys[i].color, position .. " " .. key.id) end
end
assert(restKey(nil).label == "REST" and restKey("standing").label == "REST" and restKey("sitting").label == "REST")
assert(restKey("resting").label == "WAKE" and restKey("sleeping").label == "WAKE")
assert(restKey("standing").active == false and restKey("resting").active == true and restKey("sleeping").active == true)
assert(deck.press(deck.context({ position = "resting" }), "rest").send == "stand", "WAKE from a rest stands you up")
assert(deck.press(deck.context({ position = "sleeping" }), "rest").send == "wake")
assert(deck.press(deck.context({ position = "standing" }), "rest").send == "rest")
assert(deck.press(deck.context({ position = "sitting" }), "rest").send == "rest")
assert(ids(deck.lookKeys(ground, deny({ give = true }))) == "sayto tell")
assert(ids(deck.radarKeys(flying, deny({ chaff = true }))) == "radar proximity")
assert(ids(deck.helmKeys(flying, deny({ calculate = true }))) == "")
assert(deck.press(ground, "bank", nil, deny({ bank = true })) == nil)
assert(deck.press(ground, "research", nil, deny({})).prefill == "research ")
assert(deck.press(ground, "follow") == nil and deck.press(ground, "scan") == nil, "no FOLLOW or SCAN keys any more")

-- press: a command is sent, a ▸ key prefills the command bar.
assert(deck.press(ground, "search").send == "search")
assert(deck.press(ground, "quit").prefill == "quit ", "QUIT only prefills, from the MORE menu too")
assert(deck.press(ground, "sayto", "Ruhn").prefill == "sayto Ruhn ")
assert(deck.press(ground, "tell", "  ").prefill == "tell ")
assert(deck.press(flying, "land").prefill == "land " and deck.press(flying, "launch") == nil, "launch only while docked")
assert(deck.press(docked, "launch").prefill == "launch ")
assert(deck.press(flying, "autopilot").send == "autopilot" and deck.press(passenger, "autopilot") == nil)
assert(deck.press(passenger, "aconfig").send == "aconfig")
assert(deck.press(flying, "calculate").prefill == "calculate ")
assert(deck.press(flying, "chaff").send == "chaff" and deck.press(docked, "chaff") == nil)
assert(deck.press(ground, "nope") == nil)

-- Top bar: the character only (vitals); aboard it says AT HELM, never ship values.
local top = deck.top(ground, { vitals = { hp = { text = "1600/1600", pct = 100 }, move = { text = "979/1000", pct = 98 },
  force = { text = "" } } })
assert(top.title == nil and #top.items == 2 and top.items[1].label == "HP 1600/1600" and top.items[2].color == "amber")
assert(#deck.top(ground).items == 0)
local bot = deck.top(ground, { botting = true }).items
assert(#bot == 1 and bot[1].label == "BOTTING" and bot[1].light, "the game's bot flag shows in the top bar")
assert(deck.top(ground, { vitals = { force = { text = "5/10" } } }).items[1].pct == 0)
local hud = { gauges = { { id = "shield", text = "40/100", pct = 40 }, { id = "hull", text = "N/A" },
  { id = "energy", text = "61/100", pct = 61 } }, speed = "Sp: 120/200" }
top = deck.top(flying, { vitals = { hp = { text = "1/2", pct = 50 } }, shipHud = hud, flight = { hyperReady = true } })
assert(top.title == "AT HELM" and #top.items == 1 and top.items[1].label == "HP 1/2", "ship values stay in SHIP SYSTEMS")

-- SHIP SYSTEMS: segmented rows, the throttle's speed, the hyperdrive.
local systems = deck.systems({ shipHud = hud, flight = { hyperReady = true } })
assert(#systems.rows == 2 and systems.rows[1].label == "SHIELDS" and systems.rows[2].label == "FUEL" and systems.hyper == true)
assert(systems.speed.value == 120 and systems.speed.max == 200)
assert(#deck.systems().rows == 0 and deck.systems().hyper == false and deck.systems().speed == false)
assert(deck.speed(300, 250) == "speed 250" and deck.speed(-5, 250) == "speed 0" and deck.speed("80.4") == "speed 80")
assert(deck.speed("fast", 250) == nil)

-- Room card and exits from the room panel snapshot.
assert(deck.room(nil) == false and deck.room({ name = "" }) == false)
local room = deck.room({ name = "Docking Bay 94 | Mos Eisley", planet = "Tatooine", description = { "A hangar." },
  entities = { "Ruhn" }, exits = { { dir = "north", name = "Corridor | Spaceport" }, { dir = "up" }, { dir = "portal" } } })
assert(room.name == "Docking Bay 94" and room.area == "MOS EISLEY · TATOOINE" and room.entities[1] == "Ruhn")
assert(#room.exits == 2 and room.exits[1].label == "N" and room.exits[1].name == "Corridor" and room.exits[1].note == "Spaceport")
assert(room.exits[2].label == "UP" and room.exits[2].name == "" and room.exits[2].note == "")
-- Live 2026-12-06: a station that is its own planet said "RING OF KAFRENE · RING OF KAFRENE".
assert(deck.room({ name = "Alpha Block | Ring of Kafrene", planet = "Ring Of Kafrene" }).area == "RING OF KAFRENE")
-- Live again: the game pads the area with a space ("Ring of Kafrene ").
assert(deck.room({ name = "Alpha Block | Ring of Kafrene ", planet = " Ring Of Kafrene" }).area == "RING OF KAFRENE")
room = deck.room({ name = "Plain room |" })
assert(room.name == "Plain room" and room.area == "" and #room.exits == 0 and #room.description == 0)
assert(deck.exit("north") == "north" and deck.exit("north", true) == "scan north" and deck.exit("portal") == nil)

-- Places on this deck: one row per room name, the player's first.
assert(#deck.places(nil) == 0)
local places = deck.places({ current = 3, nodes = {
  { num = 1, name = "Cantina | Mos Eisley" }, { num = 2, name = "Cantina" }, { num = 3, name = "Docking Bay 94" },
  { num = 4, name = "Customs" }, { num = 5, name = "Annex" }, { num = 6 },
} })
assert(#places == 4 and places[1].name == "Docking Bay 94" and places[1].here and places[1].vnum == 3)
assert(places[2].name == "Cantina" and places[2].rooms == 2 and places[2].vnum == 1)
assert(places[3].name == "Annex" and places[4].name == "Customs", "same size: by name")

-- Radar contacts relative to us, nearest first, the target marked.
assert(#deck.radar(nil, {}) == 0 and #deck.radar({}, nil) == 0)
local contacts = deck.radar({ x = 0, y = 0, z = 0 }, {
  { name = "Junker 32", category = "ship", x = 900, y = 300, z = 60 },
  { name = "Junker 24", category = "ship", x = 300, y = 120, z = 120 },
  { name = "Kuat Station", category = "station", x = 600, y = 0, z = -40 },
  { name = "Alpha", x = 0, y = 600, z = -40 },
  { name = "ghost", x = "?", y = 0, z = 0 },
}, "junker 24")
assert(#contacts == 4 and contacts[1].name == "Junker 24" and contacts[1].target and contacts[1].dz == 120)
assert(contacts[2].name == "Alpha" and contacts[3].name == "Kuat Station" and not contacts[3].target)
assert(deck.radar({ x = 0, y = 0, z = 0 }, { { name = "a", x = 1, y = 0, z = 0 } })[1].target == false)

-- LOOKING AT: which looks go to the panel.
assert(deck.lookTarget("look Ruhn") == "Ruhn" and deck.lookTarget("l kessa vorr ") == "kessa vorr")
assert(deck.lookTarget("examine fuel canister") == "fuel canister" and deck.lookTarget("LOOK AT Ruhn") == "Ruhn")
assert(deck.lookTarget("look") == nil and deck.lookTarget("look north") == nil and deck.lookTarget("l n") == nil)
assert(deck.lookTarget("look in bag") == nil and deck.lookTarget("say look") == nil and deck.lookTarget(nil) == nil)
assert(deck.lookTarget("look at") == nil)

-- Weapons, channels, tags.
assert(deck.fire("missile") == "fire missile" and deck.fire("rock") == nil)
assert(deck.channel("ooc") == "ooc" and deck.channel("broadcast") == "all" and deck.channel(nil) == "all")
assert(deck.tag("local") == "SAY" and deck.tag("all") == nil)
assert(#deck.FILTERS == 6 and #deck.MODES == 4 and deck.MODES[2].prefix == "say ")
print("PASS: deck context, keys, top bar, systems, room, places, radar and channels")

do -- LOOKING AT in parts: the first paragraph, the health line, what they wear, the rest
  local deck = dofile("src/domain/deck.lua")
  local parts = deck.lookParts({ "A heavyset Rodian in a", "grease-stained jumpsuit.", "", "Ruhn is in perfect health.",
    "", "Ruhn is using:", "<worn on body>    a grease-stained jumpsuit", "<held>   a hydrospanner", "Something else." })
  assert(table.concat(parts.desc, ",") == "1,2" and parts.condition == 4)
  assert(#parts.worn == 2 and parts.worn[1].slot == "worn on body" and parts.worn[2].item == "a hydrospanner" and parts.worn[2].index == 8)
  assert(table.concat(parts.rest, ",") == "9")
  local object = deck.lookParts({ "A datapad.", "It hums.", "", "A second paragraph." })
  assert(#object.desc == 2 and object.condition == nil and object.rest[1] == 4)
  assert(#deck.lookParts(nil).desc == 0)
  print("PASS: LOOKING AT splits into description, condition, worn items and the rest")
end

do -- UI-01 narrow deck: under NARROW px the three columns become one pane, chosen on a tab bar
  local deck = dofile("src/domain/deck.lua")
  assert(deck.NARROW == 768, "MudForge v2.0.6923's phone layout: innerWidth < 768 (measured live 2026-12-04)")
  local function labels(list)
    local out = {}
    for i, tab in ipairs(list) do out[i] = tab.id .. "=" .. tab.label .. (tab.active and "*" or "") end
    return table.concat(out, " ")
  end
  local ground, ship = deck.context(), deck.context({ ship = { aboard = true } })
  assert(labels(deck.panes(ground, "center")) == "left=ROOM center=RP LOG* right=MAP", labels(deck.panes(ground, "center")))
  assert(labels(deck.panes(ship, "right")) == "left=HELM center=RP LOG right=RADAR*", "aboard: the helm and the radar")
  -- A pane id names a column, so the choice holds on the ground and aboard.
  assert(deck.pane("left") == "left" and deck.pane("right") == "right" and deck.pane("center") == "center")
  assert(deck.pane("map") == nil and deck.pane(nil) == nil and deck.pane(3) == nil, "anything else is no pane")
  assert(deck.PANE == "center", "the RP LOG first: the game talks there")
  assert(labels(deck.panes(ground, "bogus")) == "left=ROOM center=RP LOG* right=MAP", "an unknown choice shows the RP LOG")
  -- step(id, n): the next or previous pane, round the bar (the plugin's shortcuts).
  assert(deck.step("center", 1) == "right" and deck.step("right", 1) == "left" and deck.step("left", -1) == "right")
  assert(deck.step("bogus", 1) == "right", "from the default")
  -- inset(width, saved): the px of the window MudForge's bars keep, phone or desktop.
  assert(deck.INSET == 92 and deck.PHONE_INSET == 160)
  assert(deck.inset(1440) == 92 and deck.inset(375) == 160 and deck.inset(720) == 160 and deck.inset(767) == 160 and deck.inset(768) == 92,
    "767 px is MudForge's phone layout, 768 its desktop one")
  assert(deck.insetKey(767) == "phoneInset" and deck.insetKey(768) == "inset")
  assert(deck.inset(375, { inset = 60, phoneInset = 140 }) == 140 and deck.inset(1440, { inset = 60, phoneInset = 140 }) == 60)
  assert(deck.inset(375, { inset = 60 }) == 160, "the desktop inset is not the phone's")
  assert(deck.insetKey(375) == "phoneInset" and deck.insetKey(1440) == "inset")
  print("PASS: the narrow deck shows one pane at a time: ROOM/HELM, RP LOG, MAP/RADAR")
end

do -- UI-01 keyboard: MudForge keeps the focus in its own prompt, so the plugin binds shortcuts too
  local deck = dofile("src/domain/deck.lua")
  local seen, actions = {}, {}
  for _, s in ipairs(deck.SHORTCUTS) do
    assert(s.key:match("^Alt%+Shift%+"), s.key .. ": MudForge binds only F keys, the numpad or Ctrl/Alt/Cmd combos")
    assert(s.key ~= "Alt+Shift+D", "Alt+Shift+D stays MudForge's Disconnect")
    assert(not seen[s.key], s.key .. " is bound once")
    seen[s.key] = true
    assert(type(s.title) == "string" and s.title:find("^LOTJ deck"), "each one is a named palette command too")
    actions[#actions + 1] = s.action .. (s.arg ~= nil and (":" .. tostring(s.arg)) or "")
  end
  assert(table.concat(actions, " ") == "pane:-1 pane:1 pane:left pane:center pane:right theme keys", table.concat(actions, " "))
  print("PASS: deck shortcuts: panes, the THEME menu and the keys, on keys MudForge allows")
end

do -- fix batch 2026-12-03: the room card carries the entity menu (ROOM-02) and the invalid-move effect (ROOM-04)
  local deck = dofile("src/domain/deck.lua")
  local actions = { { id = "look", command = "look", syntax = "look <character>" } }
  local effect = { kind = "invalidMove", reason = "Alas, you cannot go that way.", seq = 3 }
  local room = deck.room({ name = "Lobby", entities = { "A clerk." }, actions = actions, effect = effect })
  assert(room.actions[1].id == "look" and room.effect.seq == 3 and room.effect.reason == effect.reason)
  room = deck.room({ name = "Lobby" })
  assert(#room.actions == 0 and room.effect == false)
  print("PASS: the deck room card carries the entity menu and the invalid-move effect")
end

do -- DECK-11 nits: who LOOKING AT shows, and empty "Bare" slots
  local deck = dofile("src/domain/deck.lua")
  local person = deck.lookParts({ "A Rodian.", "", "Ruhn is in perfect health.", "", "Ruhn is using:",
    "<worn on body>    a jumpsuit", "<worn on hands>   Bare", "<held>  &wBare&d" })
  assert(#person.worn == 1 and person.worn[1].item == "a jumpsuit" and #person.rest == 0, "Bare slots are left out")
  local thing = deck.lookParts({ "A datapad.", "It hums." })
  assert(deck.lookWho("Ruhn", person, "Kessa") == "person")
  assert(deck.lookWho("datapad", thing, "Kessa") == "thing")
  assert(deck.lookWho("self", person, "Kessa") == "self" and deck.lookWho("ME", person, nil) == "self")
  assert(deck.lookWho("kessa", person, "Kessa") == "self", "your own name is you")
  assert(deck.lookWho("Ruhn", deck.lookParts({}), "Kessa") == nil, "no answer yet: not known")
  print("PASS: LOOKING AT knows a person from a thing and from yourself, and hides Bare slots")
end

do -- QA-05 / Comms Hub (2026-12-03): a pad opened from the dock fits the window, clear of the bars
  local deck = dofile("src/domain/deck.lua")
  local function check(win, size, inset)
    local p = deck.padPlace(win, size, inset)
    assert(p.x >= 0 and p.y >= deck.PAD_TOP and p.x + p.width <= win.width, "inside, sideways")
    assert(p.y + p.height <= win.height - inset - deck.PAD_BOTTOM, "above the command bar and its dock keys")
    return p
  end
  local live = check({ width = 1072, height = 837 }, { width = 360, height = 420 }, 92) -- the live test's viewport
  assert(live.width == 360 and live.height == 420 and live.x == 1072 - 360 - 16, "full size, at the right")
  local phone = check({ width = 375, height = 812 }, { width = 360, height = 420 }, 160)
  assert(phone.width == 375 - 16 and phone.x == 8)
  local short = check({ width = 900, height = 420 }, { width = 360, height = 420 }, 92)
  assert(short.height < 420 and short.height >= 120, "shrinks to the room left, never below 120")
  print("PASS: a dock pad opens inside the window and away from its dock key")
end

do -- ROOM-08: a HERE row is tinted only by the skin its text names (the user, 2026-12-03)
  local deck = dofile("src/domain/deck.lua")
  local room = deck.room({ name = "Cantina", entities = { "A blue-skinned Twi'lek is standing here.", "A crate.",
    "A tall man with green skin is sitting here.", "A woman in a red jacket is here.", "A grey-furred Wookiee roars." },
    entityRaws = { "A blue-skinned Twi'lek is standing here.", "[33mA crate.[0m" } })
  local here = room.here
  assert(room.mapless == true, "no vnum: a room read from its text, no map data")
  assert(deck.room({ vnum = 5, name = "Cantina" }).mapless == false)
  assert(#here == 5 and here[1].text == "A blue-skinned Twi'lek is standing here.")
  assert(here[1].tint == deck.SKIN.blue, "skin word: tinted")
  assert(here[2].raw == nil and here[2].tint == nil, "a coloured row with no skin word stays the console's colour")
  assert(here[3].tint == deck.SKIN.green)
  assert(here[4].tint == nil, "clothing is not skin")
  assert(here[5].tint == deck.SKIN.grey)
  assert(deck.tint("A Pale-skinned human") == deck.SKIN.pale and deck.tint("a gray-scaled Trandoshan") == deck.SKIN.grey)
  assert(deck.tint(nil) == nil and deck.tint("a plaid-skinned thing") == nil)
  assert(#deck.room({ name = "Empty" }).here == 0)
  print("PASS: ROOM-08 HERE names use the game's colours or the skin colour")
end

do -- UI-17: the first places of MudForge's own widgets come from the window (getWindowSize), like fitDeck
  local wide = deck.startPlaces({ width = 1920, height = 1080 })
  assert(wide.statusBar.x == 20 and wide.statusBar.y == 1080 - 96, "a wide window keeps the desktop places")
  assert(wide.commsHub.x == 1172 and wide.commsHub.y == 540)
  assert(wide.shipHud.x == 1172 and wide.shipHud.y == 20 and wide.radar.x == 1172 and wide.radar.y == 20)
  assert(wide.datapad.x == 20 and wide.datapad.y == 60)
  for _, window in ipairs({ { width = 1024, height = 768 }, { width = 768, height = 1024 }, { width = 375, height = 667 },
    { width = 320, height = 480 } }) do
    local places = deck.startPlaces(window)
    for name, size in pairs(deck.START_SIZES) do
      local p = places[name]
      local where = name .. " in " .. window.width .. "x" .. window.height .. " at " .. p.x .. "," .. p.y
      assert(p.x >= 0 and p.y >= 0, where .. ": never off the top or left edge")
      assert(p.x + size.width <= window.width or p.x <= 8, where .. ": never past the right edge (or at its margin when wider)")
      assert(p.y + size.height <= window.height or p.y <= deck.PAD_TOP, where .. ": never past the bottom edge (or at the top when taller)")
    end
  end
  local phone = deck.startPlaces({ width = 375, height = 667 })
  assert(phone.statusBar.y == 667 - deck.PHONE_INSET - 64, "a phone's status bar sits above its bigger bottom bars")
  print("PASS: UI-17 MudForge widgets start inside the window on a tablet and a phone")
end
