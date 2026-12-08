-- Fixed deck use case (src/application/deck.lua).
local rules = dofile("src/domain/deck.lua")
local app = dofile("src/application/deck.lua")

local published, sent, opened, walked, floors, recentered, autoOps = {}, {}, {}, {}, {}, 0, {}
local deck = app.new({
  rules = rules,
  publish = function(message) published[#published + 1] = message end,
  send = function(command) sent[#sent + 1] = command; return command ~= "offline" end,
  open = function(name) opened[#opened + 1] = name; return true end,
  walk = function(vnum) walked[#walked + 1] = vnum end,
  floor = function(z) floors[#floors + 1] = z end,
  recenter = function() recentered = recentered + 1 end,
  autoOp = function(op, a) autoOps[#autoOps + 1] = op .. " " .. tostring(a); return op ~= "bad" end,
})
local function last(event)
  for i = #published, 1, -1 do if published[i].event == event then return published[i] end end
end

deck.ready()
local view = last("view").view
assert(view.place == "ground" and view.room == false and view.map == false and #view.places == 0)
assert(#view.keys == 4 and view.keys[4].id == "more" and #view.keys[4].menu == 5 and #view.lookKeys == 0 and #view.helmKeys == 0 and view.weapon == "laser")
assert(#view.dock == 6 and view.dock[6].id == "settings" and view.dock[6].tip, "UI-12: SET opens the settings pad")
assert(#view.dock == 6 and view.dock[2].label == "CM" and view.dock[3].id == "inventory", "only usable dock keys")
assert(view.dock[4].id == "help" and view.dock[5].id == "auto" and view.dock[4].tip and view.dock[5].tip, "HELP and AUTO, with tooltips")
assert(view.automation == false)
assert(#view.stations == 3 and view.stations[1].active and not view.stations[2].active)
assert(#view.filters == 6 and view.filters[1].active and view.channel == "all" and view.throttle == false)

deck.vitals({ hp = { text = "10/20", pct = 50 } })
assert(last("view").view.top.items[1].label == "HP 10/20")
deck.ship({ aboard = true, piloting = true, space = true }, { gauges = { { id = "shield", text = "1/2", pct = 50 } }, speed = "Sp: 1/2" })
view = last("view").view
assert(view.place == "ship" and view.top.title == "AT HELM" and view.dock[3].id == "map" and #view.systems.rows == 1)
assert(view.systems.speed.max == 2 and view.throttle == true)
-- One place per value: no top bar label is repeated in SHIP SYSTEMS.
for _, item in ipairs(view.top.items) do
  for _, row in ipairs(view.systems.rows) do assert(not item.label:find(row.label, 1, true), item.label) end
end
assert(deck.speed(1) == true and sent[#sent] == "speed 1")
assert(deck.speed(9) == true and sent[#sent] == "speed 2", "clamped to the ship's max")
assert(deck.speed("x") == false)
deck.enemy({ name = "a droid", pct = 40 })
assert(last("view").view.combat == true and last("view").view.enemy.name == "a droid")

-- Radar and target.
deck.target({ status = "sent", name = "Junker 24" })
deck.radar({ x = 0, y = 0, z = 0 }, { { name = "Junker 24", x = 3, y = 4, z = 0 } })
view = last("view").view
assert(view.contacts[1].dist == 5 and view.contacts[1].target == true and view.target.name == "Junker 24")
deck.target({ status = "none" })
assert(last("view").view.contacts[1].target == false)
-- UI-09: a contact row's menu names the contact; FACE and COURSE need the controls.
view = last("view").view
assert(#view.contactMenu == 7 and view.contactMenu[3].id == "course" and view.contactMenu[4].label == "COURSE AWAY")
assert(deck.contact("course", 1) == true and sent[#sent] == "course 3 4 0", "COURSE flies to where the radar saw it")
assert(deck.contact("face", 1) == true and sent[#sent] == "face Junker 24")
assert(deck.contact("hail", "1") == true and last("prefill").text == "hail Junker 24 ")
assert(deck.contact("face", 2) == false and deck.contact("dock", 1) == false and deck.contact("face", "x") == false)

-- Room, holomap and places.
deck.room({ name = "Hall | Spaceport", exits = { { dir = "north" } } })
deck.map({ area = "Spaceport", current = 1, nodes = { { num = 1, name = "Hall" } } })
view = last("view").view
assert(view.room.name == "Hall" and view.room.exits[1].label == "N" and view.places[1].here)

-- Chat: the RP LOG tags the line; unread counts while another channel is open.
deck.chat({ channel = "local", sender = "Ruhn", text = "Bay fee." }, 7)
local tag = last("tag")
assert(tag.id == 7 and tag.channel == "local" and tag.tag == "SAY" and tag.sender == "Ruhn")
assert(last("view").view.filters[2].label == "SAY", "ALL shows everything: nothing unread")
deck.selectChannel("tell")
deck.chat({ channel = "clan", text = "crates" }, 8)
assert(last("tag").sender == "" and last("view").view.filters[4].label == "CLAN·1")
deck.chat({ channel = "broadcast" })
assert(last("tag").id == 8, "no line id, no tag")
assert(last("view").view.dock[2].label == "CM·1")
deck.chat({ channel = "tell", text = "dawn" }, 9)
assert(last("view").view.filters[3].label == "TELL", "the open channel stays read")
deck.chat("junk")
deck.selectChannel("clan")
view = last("view").view
assert(view.channel == "clan" and view.filters[4].active and view.filters[4].label == "CLAN")

-- Keys: send, prefill; unusable keys do nothing.
deck.ship({ aboard = true, piloting = true, space = false }, { speed = "Sp: 0/75" })
assert(last("view").view.throttle == false and deck.speed(10) == false, "docked: the throttle is a readout (SPEED needs space)")
assert(deck.key("autopilot") == true and sent[#sent] == "autopilot")
assert(deck.key("launch") == true and last("prefill").text == "launch ")
assert(deck.key("land") == false, "no land while docked")
deck.ship(nil, nil)
assert(deck.speed(1) == false, "no throttle off the controls")
assert(deck.key("sayto", "Ruhn") == true and last("prefill").text == "sayto Ruhn ")

-- Exits.
assert(deck.exit("north") == true and sent[#sent] == "north")
assert(deck.exit("north", true) == true and sent[#sent] == "scan north")
assert(deck.exit("portal") == false)

-- Stations and the window dock.
assert(deck.station("nav") == true and opened[#opened] == "nav")
assert(deck.station("eng") == true and opened[#opened] == "systems")
assert(deck.station("arms") == false and deck.station("pilot") == false)
assert(deck.dock("datapad") == true and opened[#opened] == "datapad")
assert(deck.dock("map") == true and deck.dock("comms") == true)
assert(deck.dock("inventory") == true and sent[#sent] == "inventory")
assert(deck.dock("lift") == false)
assert(deck.dock("help") == true and opened[#opened] == "help")
assert(deck.dock("auto") == true and autoOps[1] == "open nil")
assert(deck.autoOp("toggle", "automap") == true and autoOps[2] == "toggle automap" and deck.autoOp("bad") == false)
deck.automation({ open = true })
assert(last("view").view.automation.open == true)

-- Target panel.
assert(deck.lockTarget() == false and deck.face() == false, "no target yet")
assert(deck.lockTarget("Junker 32") == true and sent[#sent] == "target Junker 32")
deck.target({ status = "selected", name = "Junker 24" })
assert(deck.lockTarget("  ") == true and sent[#sent] == "target Junker 24")
assert(deck.face() == true and sent[#sent] == "face Junker 24")
assert(deck.weapon("rock") == false and deck.weapon("missile") == true and last("view").view.weapon == "missile")
assert(deck.fire() == true and sent[#sent] == "fire missile")
assert(deck.hyperspace() == false)
deck.flight({ hyperReady = true })
assert(deck.hyperspace() == true and sent[#sent] == "hyperspace")
-- NAV-07, live 2026-12-08: the game released chaff and the deck showed nothing. The CHAFF
-- key stays lit while the chaff is out.
do
local views = {}
local flying = app.new({ rules = rules, send = function() return true end,
  publish = function(message) if message.event == "view" then views[#views + 1] = message.view end end })
flying.ship({ aboard = true, piloting = true, space = true }, {})
local function chaffKey()
  for _, k in ipairs(views[#views].radarKeys) do if k.id == "chaff" then return k end end
end
assert(chaffKey() and not chaffKey().active, "no chaff out: the key is dark")
flying.flight({ hyperReady = false, chaff = true })
assert(chaffKey().active == true, "chaff out: the key is lit")
flying.flight({ hyperReady = false, chaff = false })
assert(not chaffKey().active, "the chaff cleared: dark again")
print("PASS: the CHAFF key is lit while the chaff is out")
end

-- Holomap.
deck.walk(4); deck.floor(1); deck.recenter()
assert(walked[1] == 4 and floors[1] == 1 and recentered == 1)
assert(deck.view().place == "ground")

-- The requirements check hides keys and blocks their commands.
local denied = { search = true }
local checked = app.new({ rules = rules, publish = function(message) published[#published + 1] = message end,
  send = function(command) sent[#sent + 1] = command; return true end,
  allowed = function(id) return not denied[id] end })
checked.refresh()
assert(last("view").view.keys[1].id == "rest", "search is not usable: not shown")
assert(last("view").view.peek == true, "scan allowed: exits keep PEEK")
denied.scan = true
checked.refresh()
assert(last("view").view.peek == false and checked.exit("north", true) == false, "no scan skill: no PEEK, nothing sent")
assert(checked.exit("north") == true, "the exit itself still walks")
denied.scan = nil
assert(checked.key("search") == false)
-- LOOKING AT: a look's answer goes to the panel, not the RP LOG.
local timers = {}
local looking = app.new({ rules = rules, publish = function(message) published[#published + 1] = message end,
  send = function() return true end, isPrompt = function(line) return line:match("^<") ~= nil end,
  schedule = function(ms, fn) timers[#timers + 1] = fn; return function() timers[#timers] = nil end end })
assert(looking.lookLine("unrelated") == false, "no look: nothing captured")
assert(looking.command("look") == false and looking.command("look Ruhn") == true)
assert(last("view").view.look.name == "Ruhn" and #last("view").view.look.lines == 0)
assert(looking.lookLine("") == false, "a blank line before the answer is not ours")
assert(looking.lookLine("A heavyset Rodian.") == true and looking.lookLine("He is in excellent condition.") == true)
assert(looking.lookLine(nil) == false)
assert(looking.lookLine("<52hp 100mv>") == false, "the prompt ends it and shows")
assert(looking.lookLine("Ruhn waves.") == false, "after the answer, lines stay in the log")
assert(#last("view").view.look.lines == 2 and last("view").view.look.parts.desc[1] == 1)
assert(last("view").view.look.raws[1] == "A heavyset Rodian.", "no raw line: the clean one")
looking.command("look Bo")
looking.lookLine("A droid.", "\27[33mA droid.\27[0m")
assert(last("view").view.look.raws[1] == "\27[33mA droid.\27[0m", "the panel keeps the colours")
looking.lookLine("<52hp 100mv>")
looking.command("look Kessa")
-- LotJ answers a look with the description, a blank line, then what they wear.
assert(looking.lookLine("A tall Twi'lek.") == true and looking.lookLine("  ") == true, "a blank line inside stays in")
assert(looking.lookLine("Kessa is wearing:") == true and looking.lookLine("<52hp 100mv>") == false)
assert(looking.lookLine("next") == false)
local kessa = last("view").view.look.lines
assert(#kessa == 3 and kessa[2] == "" and kessa[3] == "Kessa is wearing:", "a paragraph break is kept")
looking.command("examine crate")
timers[#timers]()
assert(looking.lookLine("late") == false, "the timer closes it")
looking.command("look droid")
for i = 1, 30 do assert(looking.lookLine("line " .. i) == true) end
assert(looking.lookLine("line 31") == false, "at most 30 lines")
local untimed = app.new({ rules = rules, publish = function() end, send = function() return true end })
untimed.command("look a")
assert(untimed.lookLine("x") == true)

-- The prompt and the comlink reach the top bar; an unchanged prompt does not redraw.
local before = #published
deck.prompt({ tone = "none", ooc = 6 })
assert(#published == before + 1)
deck.prompt({ tone = "none" })
assert(#published == before + 1, "nothing new: no redraw")
deck.prompt("junk"); deck.comm("junk")
deck.comm({ commChannel = 42, commEncrypt = true })
local labels = {}
for _, item in ipairs(last("view").view.top.items) do labels[#labels + 1] = item.label end
assert(table.concat(labels, ","):find("TONE NONE,OOC 6,COMM 42 🔒$"))
deck.comm({})
-- The position port turns REST into a lit WAKE (DECK-26).
local seated, seatedSent = nil, {}
local posed = app.new({ rules = rules, publish = function(m) if m.event == "view" then seated = m end end, position = function() return "resting" end,
  send = function(command) seatedSent[#seatedSent + 1] = command; return true end })
posed.ready()
assert(seated.view.keys[2].label == "WAKE" and seated.view.keys[2].active == true and posed.key("rest") == true and seatedSent[1] == "stand")
-- Without a CHARACTER panel the dock's INV still reads the inventory.
assert(app.new({ rules = rules, publish = function() end, send = function() return true end }).characterOp("open") == false)
-- Without the optional ports nothing opens or walks.
local bare = app.new({ rules = rules, publish = function() end, send = function() return true end })
assert(bare.station("nav") == false and bare.dock("datapad") == false and bare.dock("auto") == false and bare.autoOp("stop") == false)
bare.walk(1); bare.floor(1); bare.recenter()
print("PASS: deck gathers state, publishes the view, tags chat and turns keys into commands")

do -- UI-01: the narrow deck's pane, saved per character and back after a reload
  local rules = dofile("src/domain/deck.lua")
  local app = dofile("src/application/deck.lua")
  local saved, published = { "left" }, {}
  local function last() for i = #published, 1, -1 do if published[i].event == "view" then return published[i].view end end end
  local deck = app.new({ rules = rules, publish = function(m) published[#published + 1] = m end, send = function() return true end,
    pane = function() return saved[#saved] end, savePane = function(id) saved[#saved + 1] = id end })
  deck.ready()
  assert(last().pane == "left" and last().panes[1].active and last().panes[1].label == "ROOM", "the saved pane comes back")
  assert(deck.pane("right") == true and last().pane == "right" and saved[#saved] == "right", "a choice is saved")
  local count = #saved
  assert(deck.pane("right") == true and #saved == count, "the same pane is not saved again")
  assert(deck.pane("galaxy") == false and last().pane == "right", "no such pane")
  assert(deck.stepPane(1) == true and last().pane == "left" and deck.stepPane(-1) == true and last().pane == "right")
  deck.ship({ aboard = true, piloting = true, space = true }, {})
  assert(last().panes[3].label == "RADAR" and last().panes[3].active, "the same column aboard: the radar")
  -- Without the ports: the RP LOG, nothing saved.
  local bare = app.new({ rules = rules, publish = function(m) published[#published + 1] = m end, send = function() return true end })
  bare.ready()
  assert(last().pane == "center" and bare.pane("left") == true and last().pane == "left")
  local junk = app.new({ rules = rules, publish = function(m) published[#published + 1] = m end, send = function() return true end,
    pane = function() return "galaxy" end })
  junk.ready()
  assert(last().pane == "center", "a saved value that is no pane falls back to the RP LOG")
  print("PASS: the narrow deck's pane is saved per character and restored")
end

do -- DECK-11 nits: SAYTO/TELL/GIVE only for another person; looking at yourself shows your name
  local out = {}
  local me = "Kessa"
  local d = app.new({ rules = rules, publish = function(m) if m.event == "view" then out.view = m.view end end,
    send = function() return true end, me = function() return me end })
  d.ready()
  assert(#out.view.lookKeys == 0, "nothing looked at: no look keys")
  d.command("look Ruhn")
  assert(#out.view.lookKeys == 0, "no answer yet: no keys")
  d.lookLine("A Rodian."); d.lookLine("Ruhn is in perfect health.")
  assert(#out.view.lookKeys == 3 and out.view.look.who == "person")
  d.command("look datapad"); d.lookLine("A datapad."); d.lookLine("It hums.")
  assert(#out.view.lookKeys == 0 and out.view.look.who == "thing", "an item: no SAYTO/TELL/GIVE")
  d.command("look self"); d.lookLine("A tall Twi'lek."); d.lookLine("You are in perfect health.")
  assert(#out.view.lookKeys == 0 and out.view.look.name == "Kessa" and out.view.look.who == "self", "yourself: your name, no keys")
  me = nil
  d.command("look me"); d.lookLine("A tall Twi'lek.")
  assert(out.view.look.name == "me", "name unknown: what was typed")
  print("PASS: LOOKING AT keys only for another person, and your own name for yourself")
end

do -- ROOM-02 on the deck: a HERE row's menu choice goes to the room panel's menu
  local chosen = {}
  local d = app.new({ rules = rules, publish = function() end, send = function() return true end,
    entity = function(choice) chosen[#chosen + 1] = choice; return choice == "look:1" end })
  assert(d.entity("look:1") == true and d.entity("bad") == false and chosen[2] == "bad")
  assert(app.new({ rules = rules, publish = function() end, send = function() end }).entity("look:1") == false)
  print("PASS: a deck HERE menu choice reaches the room panel's menu")
end

do -- ONB-04 on the deck: an RP LOG line that carries commands becomes a link; a click sends one of them
  local out, sentLinks = {}, {}
  local d = app.new({ rules = rules, publish = function(m) out[#out + 1] = m end,
    send = function(command) sentLinks[#sentLinks + 1] = command; return true end })
  d.link(41, { "changes 12" })
  assert(out[#out].event == "link" and out[#out].id == 41 and out[#out].commands[1] == "changes 12")
  d.link(42, { "datanet a:/x/", "datanet b:/y/" })
  d.link(43, {})
  assert(out[#out].id == 42, "no commands: no link")
  assert(d.follow(41) == true and sentLinks[1] == "changes 12", "one command: a click sends it")
  assert(d.follow(42, 2) == true and sentLinks[2] == "datanet b:/y/", "several: the menu's choice")
  assert(d.follow(42, 3) == false and d.follow(99) == false and d.follow("x") == false, "only a link's own commands")
  for i = 1, 300 do d.link(1000 + i, { "changes " .. i }) end
  assert(d.follow(41) == false and d.follow(1300) == true, "the oldest links are forgotten")
  out = {}
  d.relink()
  local again = 0
  for _, m in ipairs(out) do if m.event == "link" then again = again + 1 end end
  assert(again == 200, "a reloaded RP LOG gets the links of the lines it still shows: " .. again)
  print("PASS: RP LOG links send only their own commands")
end

do -- I18N-02: with t, the view's labels by key (pt-BR), the English as default; relabel sends it again
  local i18n = dofile("src/domain/i18n.lua")
  local tr = i18n.new({ locales = { en = dofile("src/domain/locale-en.lua"), ["pt-BR"] = dofile("src/domain/locale-pt-BR.lua") },
    interpolate = dofile("src/domain/i18n-interpolate.lua") })
  tr.setLocale("pt-BR")
  local out = {}
  local d = app.new({ rules = rules, t = tr.t, publish = function(m) out[#out + 1] = m end,
    send = function() return true end, position = function() return "resting" end })
  local function view() for i = #out, 1, -1 do if out[i].event == "view" then return out[i].view end end end
  d.room({ name = "Cantina | Mos Eisley", exits = { { dir = "north", name = "Street" }, { dir = "up" } } })
  d.vitals({ hp = { text = "10/20", pct = 50 }, move = { text = "5/9", pct = 50 } })
  d.prompt({ time = "night", tone = "calm", ooc = 3 })
  d.comm({ commChannel = 123, commEncrypt = true })
  d.selectChannel("tell")
  d.chat({ channel = "clan", sender = "Kyle", text = "hi" }, 7)
  local v = view()
  assert(v.keys[1].label == "PROCURAR" and v.keys[2].label == "ACORDAR" and v.keys[4].label == "MAIS ▾" and v.keys[4].menu[1].label == "SALVAR", "keys, and REST's WAKE state by its own key")
  assert(v.room.exits[1].label == "N" and v.room.exits[2].label == "SOBE")
  assert(v.filters[1].label == "TODOS" and v.filters[4].label == "CLÃ·1", "a filter keeps its unread count")
  assert(v.stations[1].label == "PILOTO" and v.modes[3].label == "EMOTE" and v.modes[2].label == "FALAR")
  assert(v.panes[1].label == "SALA" and v.dock[2].label == "CM·1" and v.dock[4].label == "AJUDA" and v.dock[4].hint == "holocron")
  assert(v.dock[4].tip:find("^O Holocron"))
  local labels = {}
  for _, item in ipairs(v.top.items) do labels[#labels + 1] = item.label end
  assert(table.concat(labels, "|") == "HP 10/20|MV 5/9|☾ NOITE|TOM CALMO|OOC 3|COM 123 🔒", table.concat(labels, "|"))
  -- live check 2026-12-03: known prompt words in Portuguese, unknown ones as sent
  d.prompt({ time = "dusk", tone = "sarcastic", ambience = "quiet", ooc = 3 })
  labels = {}
  for _, item in ipairs(view().top.items) do labels[#labels + 1] = item.label end
  assert(table.concat(labels, "|"):find("CREPÚSCULO|TOM SARCASTIC|AMB CALMO", 1, true), table.concat(labels, "|"))
  d.prompt({ time = "night", tone = "calm", ooc = 3 })
  assert(v.top.items[6].tip:find("criptografada"))
  local tag
  for _, m in ipairs(out) do if m.event == "tag" then tag = m.tag end end
  assert(tag == "CLÃ")
  d.ship({ aboard = true, piloting = true, space = true }, { gauges = { { id = "hull", pct = 80 } } })
  v = view()
  assert(v.top.title == "NO LEME" and v.systems.rows[1].label == "CASCO" and v.panes[1].label == "LEME")
  assert(v.keys[1].label == "POUSAR ▸" and v.keys[1].hint == "plataforma · hangar")
  local before = #out
  d.relabel()
  assert(#out == before + 1 and out[#out].event == "view", "relabel publishes the view again")
  print("PASS: the deck view in pt-BR by key")
end

do -- DECK-27: the skills bar from the practice answer, by class; a click sends or prefills
  local out, sentSkills, learned = {}, {}, nil
  local skillBar = dofile("src/domain/skill-bar.lua").new(dofile("src/domain/skill-bar-data.lua"))
  local d = app.new({ rules = rules, publish = function(m) out[#out + 1] = m end,
    send = function(command) sentSkills[#sentSkills + 1] = command; return true end,
    skillBar = skillBar, skills = function() return learned end,
    t = function(key, vars, default) return key == "deck.skills.class.medical" and "MED" or default end })
  local function view() for i = #out, 1, -1 do if out[i].event == "view" then return out[i].view end end end
  d.ready()
  assert(#view().skills == 0, "practice not read yet: no bar")
  learned = { kick = true, ["first aid"] = true, dodge = true }
  d.refresh()
  local skills = view().skills
  assert(#skills == 2 and skills[1].label == "Combat" and skills[2].label == "MED", "class labels by key")
  assert(skills[1].keys[1].id == "kick" and skills[1].keys[1].label == "KICK")
  assert(d.skill("kick") == true and sentSkills[#sentSkills] == "kick")
  assert(d.skill("first aid") == true and out[#out].event == "prefill" and out[#out].text == "first ")
  assert(d.skill("dodge") == false and d.skill("bash") == false)
  learned = { kick = true, beg = true }
  d.ship({ aboard = true, piloting = true, space = true }, {})
  assert(#view().skills == 0 and d.skill("beg") == false, "at the helm in space: no BEG, no KICK")
  local bare = app.new({ rules = rules, publish = function(m) out[#out + 1] = m end, send = function() return true end })
  bare.ready()
  assert(#view().skills == 0 and bare.skill("kick") == false, "no skills port: no bar")
  print("PASS: the skills bar shows the learned live skills by class; a key uses the skill")
end

do -- The user (2026-12-08): every contact command on CONTACTS and the radar, the canopy's too.
  local out2, sent2 = {}, {}
  local d = app.new({ rules = rules, cockpit = dofile("src/domain/cockpit.lua"),
    publish = function(m) out2[#out2 + 1] = m end, send = function(command) sent2[#sent2 + 1] = command; return true end })
  local function last2(event) for i = #out2, 1, -1 do if out2[i].event == event then return out2[i] end end end
  d.ready()
  d.ship({ aboard = true, piloting = true, space = true }, {})
  d.radar({ x = 0, y = 0, z = 0 }, { { name = "Junker 24", x = 1000, y = 0, z = 0 } })
  local ids = {}
  for _, item in ipairs(last2("view").view.contactMenu) do ids[#ids + 1] = item.id end
  assert(table.concat(ids, " ") == "target face course away jump land hail matchvector dock board tractorbeam jam", table.concat(ids, " "))
  assert(d.contact("jump", 1) == true and last2("prefill").text == "calculate local 400 0 0 ")
  assert(d.contact("matchvector", 1) == true and sent2[#sent2] == "matchvector Junker 24")
  assert(d.contact("dock", 1) == true and last2("prefill").text == "dock Junker 24 ")
  assert(d.contact("nope", 1) == false)
  print("PASS: a contact's menu holds every command on it: course, jump, land and the canopy's")
end
