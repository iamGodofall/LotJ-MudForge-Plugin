-- CHARACTER panel use case (src/application/character.lua) with recording ports.
local rules = dofile("src/adapters/text/character-output.lua")
local Character = dofile("src/application/character.lua")

local function make(online, timers)
  local rec = { sends = {}, prefills = {}, views = {}, timers = {} }
  rec.app = Character.new({ rules = rules,
    send = function(command) rec.sends[#rec.sends + 1] = command; return online ~= false end,
    prefill = function(text) rec.prefills[#rec.prefills + 1] = text end,
    publish = function(view) rec.views[#rec.views + 1] = view end,
    isPrompt = function(line) return line:match("^Health:") ~= nil end,
    schedule = timers ~= false and function(ms, fn) rec.timers[#rec.timers + 1] = fn; return function() rec.cancelled = true end end or nil,
  })
  rec.last = function() return rec.views[#rec.views] end
  return rec
end

do -- open: the inventory tab refreshes; its answer fills the panel and leaves the RP LOG
  local rec = make()
  assert(rec.app.line("not ours") == false, "nothing captured before a refresh")
  assert(rec.app.open() == true and rec.sends[1] == "inventory")
  assert(rec.last().open and rec.last().tab == "inventory" and rec.last().loading == "inventory" and #rec.last().tabs == 4)
  assert(rec.app.line("You are carrying:") and rec.app.line("     A portable datapad"))
  assert(rec.app.line("Health: 100%  Movement: 100%") == true, "the prompt ends the answer")
  assert(rec.last().inventory[1].key == "datapad" and rec.sends[2] == "equipment", "worn items are read next")
  assert(rec.last().tab == "inventory" and rec.last().loading == "equipment")
  rec.app.line("You are using:"); rec.app.line("<worn on head>      A duraplast combat helmet (superb)")
  assert(rec.app.line("Health: 100%  Movement: 100%") == true)
  assert(rec.cancelled and rec.last().loading == false and rec.last().equipment[1].key == "helmet")
  assert(rec.app.line("Ana waves.") == false, "after the answer, lines stay in the RP LOG")
  print("PASS: a tab's answer fills the panel and stays off the RP LOG")
end

do -- tabs, stats and who; a tab already read is not sent again; the timer closes a silent answer
  local rec = make()
  rec.app.open("stats")
  assert(rec.sends[1] == "score")
  rec.app.line("Score for Testchar the Hutt")
  rec.app.line("Hit Points: 1600 of 1600     Move: 1000 of 1000")
  rec.timers[#rec.timers]()
  assert(rec.last().stats.hp == 1600 and rec.last().stats.name == "Testchar the Hutt")
  assert(rec.app.select("who") == true and rec.sends[2] == "who")
  for i = 1, 80 do rec.app.line("line " .. i) end
  assert(rec.last().loading == false, "at most 80 lines")
  assert(rec.app.select("stats") == true and #rec.sends == 2, "stats already read: shown, not sent")
  assert(rec.app.select("nope") == false and rec.app.refresh("nope") == false)
  rec.app.close()
  assert(rec.last().open == false)
  print("PASS: tabs switch, read once, and close")
end

do -- item keys: look, wear and remove send; drop prefills; wearing refreshes both lists next time
  local rec = make()
  rec.app.open("equipment")
  rec.app.line("You are using:"); rec.app.line("<worn on head>      A duraplast combat helmet (superb)"); rec.app.line("Health: 1")
  assert(rec.app.act("look", "helmet") and rec.sends[#rec.sends] == "look helmet")
  assert(rec.app.act("remove", "helmet") and rec.sends[#rec.sends] == "remove helmet")
  assert(rec.app.act("drop", "helmet") and rec.prefills[1] == "drop helmet ")
  assert(rec.app.act("wear", "") == false and rec.app.act("eat", "helmet") == false and rec.app.act("look", nil) == false)
  local before = #rec.sends
  rec.app.select("equipment")
  assert(rec.sends[before + 1] == "equipment", "after remove the list is read again")
  print("PASS: item keys act without typing")
end

do -- DECK-21: WHO name keys: TELL starts a whisper (or prefills without one), LOOK sends at once
  local rec = make()
  rec.app.open("who")
  local sent = #rec.sends
  assert(rec.app.act("tell", "Rojan") and rec.prefills[#rec.prefills] == "tell Rojan ", "no whisper port: TELL prefills")
  assert(#rec.sends == sent, "TELL sends nothing")
  assert(rec.app.act("look", "Rojan") and rec.sends[#rec.sends] == "look Rojan")
  assert(rec.app.act("tell", "") == false)
  local whispers = {}
  local panel = Character.new({ rules = rules, send = function() return true end, publish = function() end,
    prefill = function() error("no prefill") end, whisper = function(name) whispers[#whispers + 1] = name; return true end })
  assert(panel.act("tell", "Rojan") == true and whispers[1] == "Rojan", "TELL opens the whisper to Rojan")
  print("PASS: WHO names get TELL and LOOK keys")
end

do -- offline or without timers
  local rec = make(false, false)
  assert(rec.app.open() == false and rec.last().loading == false)
  assert(rec.app.act("look", "x") == false)
  local untimed = make(true, false)
  untimed.app.open()
  assert(untimed.app.line("You are carrying:") == true)
  print("PASS: offline nothing is captured; no timer, the prompt still closes it")
end

do -- I18N-02: with t, the tab labels in pt-BR; without, the catalog's English
  local i18n = dofile("src/domain/i18n.lua")
  local tr = i18n.new({ locales = { en = dofile("src/domain/locale-en.lua"), ["pt-BR"] = dofile("src/domain/locale-pt-BR.lua") },
    interpolate = dofile("src/domain/i18n-interpolate.lua") })
  tr.setLocale("pt-BR")
  local app = Character.new({ rules = rules, t = tr.t, send = function() return true end, publish = function() end })
  local tabs = app.view().tabs
  assert(tabs[1].label == "INVENTÁRIO" and tabs[2].label == "EQUIPAMENTO" and tabs[3].label == "STATUS" and tabs[4].label == "QUEM")
  assert(make().app.view().tabs[1].label == "INVENTORY")
  print("PASS: the CHARACTER tabs speak pt-BR with t")
end

do -- UI-10: with an item-kind port, items and stats carry their icon and colour group
  local kinds = dofile("src/domain/item-kind.lua")
  local rec = { views = {} }
  local app = Character.new({ rules = rules, kinds = kinds,
    send = function() return true end, prefill = function() end,
    publish = function(view) rec.views[#rec.views + 1] = view end,
    isPrompt = function(line) return line:match("^Health:") ~= nil end })
  app.open()
  app.line("You are carrying:"); app.line("     A portable datapad"); app.line("     (2) A small flashlight")
  app.line("Health: 1")
  app.line("You are using:"); app.line("<worn on head>      A duraplast combat helmet (superb)")
  app.line("Health: 1")
  local view = rec.views[#rec.views]
  assert(view.inventory[1].kind == "data" and view.inventory[1].group == "tech")
  assert(view.inventory[2].kind == "light")
  assert(view.equipment[1].kind == "head" and view.equipment[1].group == "wear")
  app.select("stats")
  app.line("Hit Points: 1600 of 1600     Move: 1000 of 1000")
  app.line("Str: 21  Dex: 12  Con: 22  Int: 19  Wis: 22  Cha: 16  Lck: ??  Frc: ??")
  app.line("Health: 1")
  view = rec.views[#rec.views]
  assert(view.stats.stats[1].name == "STR" and view.stats.stats[1].icon == "str" and view.stats.stats[1].group == "arms")
  assert(view.icons.hp[1] == "hp" and view.icons.hp[2] == "arms" and view.icons.credits[1] == "credits")
  print("PASS: items and stats carry their icon and colour group")
end

do -- without the port, nothing changes
  local rec = make()
  rec.app.open()
  rec.app.line("You are carrying:"); rec.app.line("     A portable datapad"); rec.app.line("Health: 1")
  assert(rec.last().inventory[1].kind == nil and rec.last().icons == nil)
  print("PASS: no item-kind port, no icons")
end
