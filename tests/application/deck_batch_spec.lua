-- PERF-02 (src/application/deck.lua): one GMCP packet updates several parts
-- of the deck (ship, radar, game state); inside batch(fn) they publish one view.
local rules = dofile("src/domain/deck.lua")
local app = dofile("src/application/deck.lua")
local published = {}
local deck = app.new({ rules = rules, publish = function(m) published[#published + 1] = m end,
  send = function() return true end, open = function() return true end })
local function views()
  local n = 0
  for _, m in ipairs(published) do if m.event == "view" then n = n + 1 end end
  return n
end
deck.ready()
local before = views()
deck.batch(function()
  deck.vitals({ hp = { text = "10/20", pct = 50 } })
  deck.ship({ aboard = true, piloting = true, space = true }, { gauges = {}, speed = "Sp: 1/2" })
  deck.batch(function() deck.refresh() end)
  assert(views() == before, "nothing published inside the batch")
end)
assert(views() == before + 1, "one view for the whole batch")
local view = published[#published].view
assert(view.place == "ship" and view.top.items[1].label == "HP 10/20", "with every change")

before = views()
deck.batch(function() end)
assert(views() == before, "no change, no view")

local ok = pcall(deck.batch, function() deck.refresh(); error("boom") end)
assert(not ok and views() == before + 1, "an error still publishes and leaves the batch")
deck.refresh()
assert(views() == before + 2, "refresh publishes again after an error")
print("PASS: batch publishes one view")
