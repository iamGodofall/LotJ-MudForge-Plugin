-- Opponent panel use case (src/application/opponent-panel.lua, HUD-04).
local OpponentPanel = dofile("src/application/opponent-panel.lua")
local rules = dofile("src/domain/opponent-panel.lua")
local hud = dofile("src/domain/vitals-hud.lua")

local views, shown, sent, connected = {}, {}, {}, true
local app = OpponentPanel.new({
  enemy = hud.enemy, rules = rules,
  publish = function(view) views[#views + 1] = view end,
  show = function() shown[#shown + 1] = "show" end,
  hide = function() shown[#shown + 1] = "hide" end,
  send = function(command) if not connected then return false end; sent[#sent + 1] = command; return true end,
})

assert(app.action("kick") == false and #sent == 0, "no opponent, no action")
app.observe({ name = "&Ra &Wstormtrooper", percent = 42 })
assert(views[1].visible and views[1].name == "a stormtrooper" and shown[1] == "show")
app.observe({ name = "&Ra &Wstormtrooper", percent = 30 })
assert(views[2].pct == 30 and #shown == 1, "the panel shows once per fight")
assert(app.action("kick") == true and sent[1] == "kick")
assert(app.action("flee") == true and sent[2] == "flee")
assert(app.action("kill") == false and app.action(nil) == false and #sent == 2, "only listed actions")
connected = false
assert(app.action("bash") == false, "a refused send is reported")
connected = true

app.observe({})
assert(views[3].visible == false and shown[2] == "hide", "the fight ends, the panel hides")
app.observe(nil)
assert(#shown == 2, "already hidden")
assert(app.action("kick") == false)

app.observe({ name = "a droid", percent = 9 })
app.refresh()
assert(views[#views].name == "a droid" and views[#views].band == "low", "refresh re-sends the view")
app.reset()
assert(views[#views].visible == false and shown[#shown] == "hide")
print("PASS: opponent panel use case shows, hides and sends only sourced actions")
