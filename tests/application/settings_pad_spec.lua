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
