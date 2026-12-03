-- Player colours use case (src/application/ui-colors.lua, UI-12): load, set,
-- clear, reset per group, stored per world, listeners after each change.
local themes = dofile("src/domain/deck-themes.lua")
local rules = dofile("src/domain/ui-colors.lua").new(themes)
local Colors = dofile("src/application/ui-colors.lua")

local store = { { keys = { amber = "#112233" } } }
local function make(save)
  return Colors.new({ rules = rules, load = function() return store[#store] end,
    save = save or function(values) store[#store + 1] = values; return true end })
end
local colors = make()
assert(colors.get().keys.amber == "#112233", "loads the stored picks")
local heard = 0
colors.onChange(function() heard = heard + 1 end)
assert(colors.set("keys", "blue", "#abcdef") == true and store[#store].keys.blue == "#ABCDEF" and heard == 1)
assert(colors.set("text", "paper", "#FFFFFF") == true and store[#store].text.paper == "#FFFFFF")
local ok, reason = colors.set("keys", "nope", "#FFFFFF")
assert(ok == false and reason == "unknown" and heard == 2)
ok, reason = colors.set("keys", "red", "crimson")
assert(ok == false and reason == "value")
ok, reason = colors.set("other", "red", "#FFFFFF")
assert(ok == false and reason == "unknown")
assert(colors.clear("keys", "blue") == true and colors.get().keys.blue == nil and heard == 3)
assert(colors.clear("keys", "nope") == false)
assert(colors.reset("keys") == 1 and colors.get().keys.amber == nil and colors.get().text.paper == "#FFFFFF", "keys only")
assert(colors.reset("text") == 1 and colors.get().text.paper == nil)
assert(colors.reset("keys") == 0, "nothing left")
assert(colors.reset("other") == 0)
print("PASS: colours set, clear and reset per group, stored and heard")

local refused = make(function() return false end)
local _, why = refused.set("keys", "green", "#00FF00")
assert(why == "unsaved" and refused.get().keys.green == "#00FF00", "kept for this session")
local count, why2 = refused.reset("keys")
assert(count == 1 and why2 == "unsaved")
print("PASS: a refused save is reported")
