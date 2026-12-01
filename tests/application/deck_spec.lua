-- Fixed deck use case (src/application/deck.lua).
local rules = dofile("src/domain/deck.lua")
local app = dofile("src/application/deck.lua")

local published, sent, opened = {}, {}, {}
local deck = app.new({
  rules = rules,
  publish = function(message) published[#published + 1] = message end,
  send = function(command) sent[#sent + 1] = command; return command ~= "offline" end,
  open = function(station) opened[#opened + 1] = station; return true end,
})
local function last(event)
  for i = #published, 1, -1 do if published[i].event == event then return published[i] end end
end

deck.ready()
local view = last("view").view
assert(view.place == "ground" and view.room == false and view.ship == false and #view.keys == 5)

deck.vitals({ hp = { text = "10/20" } })
assert(last("view").view.vitals[1] == "HP 10/20")
deck.ship({ aboard = true, piloting = true, space = true }, { gauges = { { label = "SH", text = "1/2", pct = 50 } }, speed = "Sp: 1/2" })
view = last("view").view
assert(view.place == "ship" and view.ship.speed == "Sp: 1/2" and view.vitals[2]:find("SHIP"))
assert(deck.key("land") == true and sent[#sent] == "land")
assert(deck.key("launch") == false, "launch is dark in space")
deck.ship(nil, nil)
assert(last("view").view.ship == false)
deck.enemy({ name = "a droid", pct = 40 })
assert(last("view").view.combat == true and last("view").view.enemy.name == "a droid")
deck.flight({ hyperReady = true })
deck.target({ status = "sent", name = "Junker 24" })
deck.radar({ contacts = 2 })
view = last("view").view
assert(view.target.name == "Junker 24" and view.radar.contacts == 2)

-- Room: description lines already printed are taken back out of the terminal.
local before = #published
deck.room({ name = "Hall", description = { "A hall." } })
assert(published[before + 1].event == "retract" and published[before + 1].lines[1] == "A hall.")
deck.room({ name = "Dark", description = {} })
assert(last("view").view.room.name == "Dark")

-- Chat: log, unread counts, channel filter.
deck.chat({ channel = "ooc", sender = "Kyle", text = "hi" })
deck.chat({ channel = "broadcast", text = "news" })
deck.chat("junk")
view = last("view").view
assert(#view.log == 2 and view.log[2].channel == "all" and view.unread.ooc == 1)
deck.selectChannel("ooc")
view = last("view").view
assert(view.channel == "ooc" and view.unread.ooc == nil)
deck.chat({ channel = "ooc", text = "again" })
assert(last("view").view.unread.ooc == nil, "reading the channel keeps it read")
for i = 1, 45 do deck.chat({ channel = "local", text = "m" .. i }) end
assert(#last("view").view.log == 40, "the log keeps the last 40")

-- Terminal lines and the command slot.
assert(deck.line("You see a hall.", true) == true and last("line").text == "You see a hall." and last("line").id == 1)
assert(deck.line("hidden", false) == false and deck.line(nil, true) == false)
assert(deck.submit("look") == true and sent[#sent] == "look")
assert(deck.submit("   ") == false and deck.submit(nil) == false)
assert(deck.submit("offline") == false)
assert(deck.key("look") == true and sent[#sent] == "look")
assert(deck.open("nav") == true and opened[1] == "nav")
local bare = app.new({ rules = rules, publish = function() end, send = function() return true end })
assert(bare.open("nav") == false, "no open port, nothing opens")
assert(deck.view().place == "ground")
print("PASS: deck gathers state, publishes the view and sends commands")
