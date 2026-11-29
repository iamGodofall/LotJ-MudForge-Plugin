-- Event feed use case (src/application/event-feed.lua, HUD-02).
local EventFeed = dofile("src/application/event-feed.lua")
local rules = dofile("src/domain/event-feed.lua")
local combat = dofile("src/domain/combat-line.lua")
local flight = dofile("src/domain/flight-events.lua")

local sent, clock, terminal = {}, 0, {}
local app = EventFeed.new({
  rules = rules, combat = combat.classify, flight = flight.classify,
  publish = function(message) sent[#sent + 1] = message end,
  now = function() return clock end,
  terminal = {
    hide = function() terminal[#terminal + 1] = "hide"; return true end,
    show = function() terminal[#terminal + 1] = "show"; return true end,
  },
})

app.readLine("You say 'hello'")
app.readLine(nil)
assert(#sent == 0, "other lines make no effect")
app.readLine("Your blaster bolt hits a stormtrooper. (42)")
assert(sent[1].event == "effect" and sent[1].effect.text == "42" and sent[1].effect.tone == "dealt")
app.readLine("A stormtrooper's blaster bolt hits you.")
assert(sent[2].effect.type == "flash")

app.observeVitals({ hp = 100 })
app.observeVitals({ move = 3 })
app.observeVitals("x")
assert(#sent == 2, "the first HP is a baseline")
app.observeVitals({ hp = 90 })
assert(sent[3].effect.text == "-10" and sent[3].effect.tone == "taken")
app.observeVitals({ hp = 95 })
assert(#sent == 3, "healing shows nothing")

app.readLine("A burst of chaff is released from the ship.")
assert(sent[4].event == "toast" and sent[4].toast.text == "Chaff released" and sent[4].toast.count == 1)
clock = 1000
app.readLine("A burst of chaff is released from the ship.")
assert(sent[5].toast.key == sent[4].toast.key and sent[5].toast.count == 2, "a repeat counts up")
clock = 1000 + rules.REPEAT_MS
app.readLine("A burst of chaff is released from the ship.")
assert(sent[6].toast.key ~= sent[4].toast.key and sent[6].toast.count == 1)

app.disconnected()
assert(sent[7].event == "toast" and sent[7].toast.text == "Connection lost")
app.observeVitals({ hp = 10 })
assert(#sent == 7, "after a disconnect the next HP is a new baseline")
app.connected()
assert(sent[8].toast.text == "Connected")

-- Collapsible terminal: one toggle hides and shows MudForge's terminal widget.
assert(app.toggleTerminal() == true and terminal[1] == "hide")
assert(sent[9].event == "terminal" and sent[9].collapsed == true)
assert(app.toggleTerminal() == false and terminal[2] == "show" and sent[10].collapsed == false)
assert(app.state().terminalCollapsed == false)
app.refresh()
assert(sent[11].event == "terminal" and sent[11].collapsed == false, "refresh re-sends the terminal state")
assert(app.command("terminal")[1] == "terminal hidden" and terminal[3] == "hide")
assert(app.command(" terminal ")[1] == "terminal shown")
assert(app.command("")[1]:find("lotj-feed terminal", 1, true))

-- A host that refuses (hideWidget returns false) keeps the terminal state.
local refused = EventFeed.new({ rules = rules, combat = combat.classify, flight = flight.classify,
  publish = function() end, now = function() return 0 end,
  terminal = { hide = function() return false end, show = function() return false end } })
assert(refused.toggleTerminal() == false and refused.state().terminalCollapsed == false)
print("PASS: event feed use case publishes effects, toasts and the terminal toggle")
