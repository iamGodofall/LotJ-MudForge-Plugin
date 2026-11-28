-- Settings rules (src/domain/settings.lua, FND-06).
local rules = dofile("src/domain/settings.lua")

local values = rules.merge(nil)
assert(values.auto_radar == true and values.gag_blanklines == false and values.aurebesh == true)
values = rules.merge({ auto_radar = false, gag_blanklines = "yes", old_key = true })
assert(values.auto_radar == false, "saved booleans win")
assert(values.gag_blanklines == false, "a non-boolean falls back to the default")
assert(values.old_key == nil, "unknown keys are dropped")
assert(rules.parse("ON") == true and rules.parse("não") == false and rules.parse("0") == false and rules.parse("x") == nil and rules.parse(nil) == nil)
assert(rules.known("numpad_movement") and not rules.known("nope"))
for _, item in ipairs(rules.list) do assert(type(item.default) == "boolean" and item.label ~= "") end
print("PASS: settings defaults, merge of old saves and on/off words")
