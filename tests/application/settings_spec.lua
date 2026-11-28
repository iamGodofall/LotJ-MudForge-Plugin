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
assert(settings.command("gag_blanklines talvez")[1]:find("valor inválido", 1, true))
assert(settings.command("nope on")[1]:find("ajuste desconhecido: nope", 1, true))
assert(settings.command(nil)[2]:find("^auto_tabs=off"))
print("PASS: lotj-set lists, sets and toggles")

do -- storage refused: the change holds for this session and says so
  local failing = Settings.new({ rules = rules, load = function() return nil end, save = function() return false end })
  local ok, reason = failing.set("auto_radar", false)
  assert(ok == true and reason == "unsaved" and failing.get("auto_radar") == false)
  assert(failing.command("auto_tabs off")[1] == "auto_tabs=off · não salvo: vale só até fechar o MudForge")
  assert(failing.command({ "auto_tabs", "on" })[1]:find("^auto_tabs=on"), "a word list is accepted too")
  print("PASS: a refused save is reported, not hidden")
end
