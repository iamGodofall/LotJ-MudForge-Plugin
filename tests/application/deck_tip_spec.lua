-- COMMS-05: a game tip becomes a popup over the RP LOG (src/application/deck.lua).
local rules = dofile("src/domain/deck.lua")
local app = dofile("src/application/deck.lua")
local published = {}
local deck = app.new({ rules = rules, publish = function(message) published[#published + 1] = message end,
  send = function() return true end, open = function() return true end })
deck.tip("Use HELP NEWBIE.", 12)
local last = published[#published]
assert(last.event == "tip" and last.id == 12 and last.text == "Use HELP NEWBIE.")
local before = #published
deck.tip("")
deck.tip(nil)
assert(#published == before, "no text: no popup")
print("PASS: a tip is published for the popup with its line id")
