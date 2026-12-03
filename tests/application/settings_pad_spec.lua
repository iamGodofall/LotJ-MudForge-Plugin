-- Settings pad use case (src/application/settings-pad.lua, UI-12): the switches
-- of src/domain/settings.lua as one view, a toggle per switch, restore defaults,
-- and a fresh view whenever a switch changes anywhere (lotj-set, the deck's AUTO panel).
local rules = dofile("src/domain/settings.lua")
local Settings = dofile("src/application/settings.lua")
local Pad = dofile("src/application/settings-pad.lua")

local function fill(text, vars)
  return (text:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
end
local function make(saved, save, noT)
  local settings = Settings.new({ rules = rules, load = function() return saved end, save = save or function() return true end })
  local sent, shown = {}, 0
  local pad = Pad.new({ settings = settings, rules = rules,
    t = not noT and function(key, vars, default) return key == "setting.deck" and "CONSOLE" or fill(default, vars) end or nil,
    publish = function(message) sent[#sent + 1] = message end,
    show = function() shown = shown + 1 end })
  return pad, settings, sent, function() return shown end
end

do -- the view: every switch in order, with its name, label, tip, value and default
  local pad, _, sent = make({ aurebesh = false })
  pad.ready()
  local view = sent[#sent]
  assert(view.event == "view" and view.tab == "general" and view.tabs[1].id == "general")
  assert(#view.general == #rules.list, "one row per switch")
  for index, item in ipairs(rules.list) do
    local row = view.general[index]
    assert(row.key == item.key and row.default == item.default and row.label == item.label and row.tip == item.tip, item.key)
  end
  local function row(key) for _, r in ipairs(view.general) do if r.key == key then return r end end end
  assert(row("aurebesh").on == false and row("auto_radar").on == true, "values come from the store")
  assert(row("deck").name == "CONSOLE" and row("auto_radar").name == "AUTO RADAR", "names in the player's language")
  assert(view.changed == 1, "how many switches differ from their defaults")
  print("PASS: the settings pad view lists every switch")
end

-- One spec per setting: the pad's toggle flips it, stores it and redraws.
for _, item in ipairs(rules.list) do
  local stored = {}
  local pad, settings, sent = make(nil, function(values) stored = values; return true end)
  pad.toggle(item.key)
  assert(settings.get(item.key) == not item.default and stored[item.key] == not item.default, item.key .. " toggles and is stored")
  local view = sent[#sent]
  for _, r in ipairs(view.general) do
    if r.key == item.key then assert(r.on == not item.default, item.key .. " redrawn") end
  end
  pad.toggle(item.key)
  assert(settings.get(item.key) == item.default, item.key .. " toggles back")
end
print("PASS: every switch toggles from the pad, is stored and redrawn")

do -- restore defaults, changes from elsewhere, unknown keys, refused saves, open
  local pad, settings, sent, shown = make({ aurebesh = false, deck = false })
  pad.reset()
  assert(settings.get("aurebesh") == true and settings.get("deck") == true)
  assert(sent[#sent].note == "2 switches back to their defaults.", sent[#sent].note)
  assert(sent[#sent].changed == 0)
  local count = #sent
  pad.reset()
  assert(sent[#sent].note == "Every switch already has its default.")
  settings.set("gag_blanklines", true)
  assert(#sent == count + 2 and sent[#sent].general[3].on == true, "a change from lotj-set redraws the pad")
  pad.toggle("nope")
  assert(sent[#sent].note == "Unknown setting: nope")
  local plain, _, plainSent = make({}, nil, true)
  plain.toggle("nope")
  assert(plainSent[#plainSent].note == "Unknown setting: nope" and plainSent[#plainSent].general[1].name == "AUTO RADAR", "no t: English")
  pad.open()
  assert(shown() == 1 and sent[#sent].event == "view", "open shows and draws")
  print("PASS: restore defaults, outside changes and errors")
end

do -- storage refused: the pad says the change lasts only this session
  local pad, _, sent = make({}, function() return false end)
  pad.toggle("auto_radar")
  assert(sent[#sent].note == "Not saved: it lasts until MudForge closes.", tostring(sent[#sent].note))
  pad.reset()
  assert(sent[#sent].note == "Not saved: it lasts until MudForge closes.")
  print("PASS: a refused save shows on the pad")
end

do -- UI-12 colours: KEYS and TEXT tabs over the colours use case
  local themes = dofile("src/domain/deck-themes.lua")
  local colorRules = dofile("src/domain/ui-colors.lua").new(themes)
  local Colors = dofile("src/application/ui-colors.lua")
  local stored = { keys = { red = "#FF0000" } }
  local colors = Colors.new({ rules = colorRules, load = function() return stored end, save = function() return true end })
  local settings = Settings.new({ rules = rules, load = function() return nil end, save = function() return true end })
  local sent = {}
  local pad = Pad.new({ settings = settings, rules = rules, colors = colors, colorRules = colorRules,
    themeVars = function() return themes.get("neutral").vars end,
    t = function(_, vars, default) return fill(default, vars) end,
    publish = function(message) sent[#sent + 1] = message end })
  pad.ready()
  local view = sent[#sent]
  assert(#view.tabs == 3 and view.tabs[2].id == "keys" and view.tabs[3].id == "text" and view.tabs[3].label == "TEXT")
  assert(view.changed == 0, "GENERAL counts its switches")
  pad.tab("keys")
  view = sent[#sent]
  assert(view.tab == "keys" and view.changed == 1)
  assert(view.keys[4].id == "red" and view.keys[4].value == "#FF0000" and view.keys[4].name == "RED KEYS" and view.keys[4].changed)
  pad.color("keys", "blue", "#00ccff")
  assert(colors.get().keys.blue == "#00CCFF" and sent[#sent].changed == 2)
  pad.color("keys", "blue", "bad")
  assert(sent[#sent].note == "Not a colour: bad")
  pad.colorDefault("keys", "blue")
  assert(colors.get().keys.blue == nil and sent[#sent].changed == 1)
  pad.reset()
  assert(colors.get().keys.red == nil and sent[#sent].note == "1 colours back to their defaults.")
  pad.tab("text")
  view = sent[#sent]
  assert(view.tab == "text" and view.text[1].id == "paper" and view.text[1].name == "GAME TEXT")
  pad.color("text", "paper", "#FFFFFF")
  local count = #sent
  colors.set("text", "note", "#FFFFFF")
  assert(#sent == count + 1 and sent[#sent].changed == 2, "outside colour changes redraw")
  pad.reset()
  assert(next(colors.get().text) == nil)
  pad.reset()
  assert(sent[#sent].note == "Every colour already has its default.")
  pad.tab("nope")
  assert(sent[#sent].tab == "text", "an unknown tab is ignored")
  pad.tab("general")
  pad.reset()
  assert(sent[#sent].tab == "general" and sent[#sent].note == "Every switch already has its default.")
  print("PASS: KEYS and TEXT tabs pick, clear and restore colours")
end

do -- refused colour saves show on the pad
  local themes = dofile("src/domain/deck-themes.lua")
  local colorRules = dofile("src/domain/ui-colors.lua").new(themes)
  local colors = dofile("src/application/ui-colors.lua").new({ rules = colorRules, load = function() return nil end, save = function() return false end })
  local settings = Settings.new({ rules = rules, load = function() return nil end, save = function() return true end })
  local sent = {}
  local pad = Pad.new({ settings = settings, rules = rules, colors = colors, colorRules = colorRules,
    themeVars = function() return themes.get("neutral").vars end, publish = function(m) sent[#sent + 1] = m end })
  pad.tab("keys")
  pad.color("keys", "amber", "#FFAA00")
  assert(sent[#sent].note == "Not saved: it lasts until MudForge closes.")
  pad.reset()
  assert(sent[#sent].note == "Not saved: it lasts until MudForge closes.")
  print("PASS: refused colour saves are reported")
end

do -- UI-12 CHAT: the RP LOG tabs, named and with their channels, added, edited, removed, reset
  local tabRules = dofile("src/domain/chat-tabs.lua")
  local saveOk = true
  local chatTabs = dofile("src/application/chat-tabs.lua").new({ rules = tabRules,
    load = function() return nil end, save = function() return saveOk end })
  local settings = Settings.new({ rules = rules, load = function() return nil end, save = function() return true end })
  local sent = {}
  local pad = Pad.new({ settings = settings, rules = rules, chatTabs = chatTabs, chatTabRules = tabRules,
    publish = function(message) sent[#sent + 1] = message end })
  local function last() return sent[#sent] end
  pad.ready()
  local view = last()
  assert(view.tabs[2].id == "chat" and view.tabs[2].label == "CHAT" and #view.chat == 5 and not view.chatFull)
  local say = view.chat[1]
  assert(say.id == "local" and say.label == "SAY" and say.name == "" and #say.channels == 5)
  assert(say.channels[1].label == "SAY" and say.channels[1].on and not say.channels[2].on and say.channels[4].label == "CN")
  pad.tab("chat")
  assert(last().tab == "chat" and last().changed == 0)
  pad.chatAdd()
  assert(#last().chat == 6 and last().chat[6].label == "T1" and last().changed == 1)
  local before = #sent
  pad.chatToggle("t1", "tell")
  assert(#sent == before + 1, "one redraw for the pad's own change")
  assert(last().chat[6].channels[2].on)
  pad.chatRename("t1", "RP")
  assert(last().chat[6].name == "RP")
  pad.chatToggle("t1", "local"); pad.chatToggle("t1", "tell")
  assert(last().note == "A tab shows at least one channel.")
  for _ = 1, 2 do pad.chatAdd() end
  assert(last().chatFull)
  pad.chatAdd()
  assert(last().note == "At most 8 tabs.")
  pad.chatRemove("t1")
  assert(#last().chat == 7)
  saveOk = false
  pad.chatRename("t2", "x")
  assert(last().note == "Not saved: it lasts until MudForge closes.")
  pad.reset()
  assert(last().note == "Not saved: it lasts until MudForge closes." and #last().chat == 5)
  saveOk = true
  pad.reset()
  assert(last().note == "The chat tabs already are the deck's own.")
  chatTabs.remove("ooc")
  pad.reset()
  assert(last().note == "Chat tabs back to the deck's own." and #last().chat == 5)
  print("PASS: CHAT adds, names, edits, removes and resets the RP LOG tabs")
end
