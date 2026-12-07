-- UI-19: picking a deck theme on a phone tells the player, once per world, how to hide
-- MudForge's own Quick Actions row (Look/Inv/Who/Score): a plugin cannot turn it off
-- (docs/mudforge-feedback.md 2.7). src/application/quick-actions-tip.lua.
local Tip = dofile("src/application/quick-actions-tip.lua")

local function make(width, saved)
  local rec = { notes = {}, tips = {}, saved = saved or {}, order = {} }
  rec.tip = Tip.new({
    narrow = 720,
    width = function() return width end,
    seen = function() return rec.saved.quickActionsTip == true end,
    markSeen = function() rec.saved.quickActionsTip = true end,
    note = function(text) rec.notes[#rec.notes + 1] = text end,
    popup = function(text) rec.tips[#rec.tips + 1] = text; rec.order[#rec.order + 1] = "popup" end,
    showLog = function() rec.order[#rec.order + 1] = "log" end,
    t = function(key) return "[" .. key .. "]" end,
  })
  return rec
end

local phone = make(375)
assert(phone.tip.themeChosen() == true, "a phone gets the tip")
assert(phone.notes[1] == "[tip.quickActions]", "the tip stays in the RP LOG")
assert(phone.tips[1] == "[tip.quickActions]", "and pops up over it")
assert(phone.saved.quickActionsTip == true, "it is remembered")
assert(phone.order[1] == "log" and phone.order[2] == "popup",
  "the phone deck turns to the RP LOG first: the popup shows only over it")
assert(phone.tip.themeChosen() == false and #phone.notes == 1 and #phone.tips == 1, "only once")
print("PASS: a phone gets the Quick Actions tip once")

local later = make(375, { quickActionsTip = true })
assert(later.tip.themeChosen() == false and #later.notes == 0, "seen in an earlier session: no tip")
print("PASS: a tip seen before is not shown again")

local wide = make(1280)
assert(wide.tip.themeChosen() == false and #wide.notes == 0 and #wide.order == 0 and wide.saved.quickActionsTip == nil,
  "a wide window has no Quick Actions row, and the tip waits for a phone")
local edge = make(720)
assert(edge.tip.themeChosen() == false, "720 px is the wide deck")
print("PASS: a wide window gets no tip and keeps it for a phone")

local unknown = make(nil)
assert(unknown.tip.themeChosen() == false, "no window size: no tip")
print("PASS: no window size, no tip")
