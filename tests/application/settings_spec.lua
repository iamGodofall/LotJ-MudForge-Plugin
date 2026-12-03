-- Settings use case (src/application/settings.lua, FND-06) with a recording storage port.
local rules = dofile("src/domain/settings.lua")
local Settings = dofile("src/application/settings.lua")

local saved = { { auto_tabs = false } }
local function make()
  return Settings.new({ rules = rules,
    load = function() return saved[#saved] end,
    save = function(values) saved[#saved + 1] = values; return true end })
end

local settings = make()
assert(settings.get("auto_tabs") == false and settings.get("auto_radar") == true, "load merges the saved table")
local seen = {}
settings.onChange("aurebesh", function(on) seen[#seen + 1] = on end)
assert(settings.set("aurebesh", false) == true and saved[#saved].aurebesh == false and seen[1] == false)
assert(settings.set("auto_radar", false) and #seen == 1, "listeners only hear their own key")
local ok, reason = settings.set("nope", true)
assert(ok == false and reason == "unknown")
ok, reason = settings.set("auto_radar", "yes")
assert(ok == false and reason == "value")
assert(make().get("aurebesh") == false, "a new session reads the stored values")
print("PASS: settings load, save and notify")

local lines = settings.command("")
assert(#lines == #rules.list and lines[1] == "auto_radar=off · " .. rules.list[1].label)
assert(settings.command("gag_blanklines on")[1] == "gag_blanklines=on" and settings.get("gag_blanklines"))
assert(settings.command("  gag_blanklines ")[1] == "gag_blanklines=off", "no value toggles")
assert(settings.command("gag_blanklines maybe")[1]:find("invalid value", 1, true))
assert(settings.command("nope on")[1]:find("unknown setting: nope", 1, true))
assert(settings.command(nil)[2]:find("^auto_tabs=off"))
print("PASS: lotj-set lists, sets and toggles")

do -- storage refused: the change holds for this session and says so
  local failing = Settings.new({ rules = rules, load = function() return nil end, save = function() return false end })
  local ok, reason = failing.set("auto_radar", false)
  assert(ok == true and reason == "unsaved" and failing.get("auto_radar") == false)
  assert(failing.command("auto_tabs off")[1] == "auto_tabs=off · not saved: it lasts until MudForge closes")
  assert(failing.command({ "auto_tabs", "on" })[1]:find("^auto_tabs=on"), "a word list is accepted too")
  print("PASS: a refused save is reported, not hidden")
end

do -- UI-12: reset() restores every default in one save; "*" listeners hear every key
  local store = { { aurebesh = false, deck = false, auto_radar = true } }
  local s = Settings.new({ rules = rules, load = function() return store[#store] end,
    save = function(values) store[#store + 1] = values; return true end })
  local all, own = {}, {}
  s.onChange("*", function(value, key) all[#all + 1] = key .. "=" .. tostring(value) end)
  s.onChange("deck", function(on) own[#own + 1] = on end)
  s.set("gag_blanklines", true)
  assert(all[1] == "gag_blanklines=true", "a * listener gets the value and the key")
  local saves = #store
  local changed = s.reset()
  assert(#store == saves + 1, "one save for the whole reset")
  for _, item in ipairs(rules.list) do assert(s.get(item.key) == item.default, item.key .. " back to its default") end
  table.sort(changed)
  assert(table.concat(changed, ",") == "aurebesh,deck,gag_blanklines", "reset names only what changed")
  assert(own[1] == true, "key listeners hear the reset")
  assert(#s.reset() == 0, "a second reset changes nothing")
  local unsaved = Settings.new({ rules = rules, load = function() return { aurebesh = false } end, save = function() return false end })
  local _, reason = unsaved.reset()
  assert(reason == "unsaved")
  print("PASS: reset restores the defaults in one save and notifies")
end
