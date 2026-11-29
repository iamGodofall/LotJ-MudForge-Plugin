-- HUD-02 acceptance: combat and system events become effects in the event
-- feed (damage numbers, a hurt flash, toasts that count repeats), and the feed
-- collapses MudForge's terminal through hideWidget/showWidget("terminal", true).
-- Still to check in MudForge: the overlay over real combat and hiding the terminal.
local fake_host = dofile("tests/support/fake_host.lua")
local FEED = "lotj-event-feed"

local host = fake_host.new()
host.loadPlugin()
assert(host.widgets[FEED] and host.widgets[FEED].config.transparent == true, "transparent overlay widget")
host.line("Your blaster bolt hits a stormtrooper. (42)")
assert(host.last(FEED) == nil, "nothing is sent before the page is ready")
host.post(FEED, "ready")
assert(host.last(FEED, "terminal").collapsed == false, "ready sends the terminal state")

host.line("Your blaster bolt hits a stormtrooper. (42)")
assert(host.last(FEED, "effect").effect.text == "42")
host.line("A stormtrooper's blaster bolt hits you.")
assert(host.last(FEED, "effect").effect.type == "flash")
host.gmcp("Char.Vitals", { hp = 100, maxHp = 100 })
host.gmcp("Char.Vitals", { hp = 91 })
assert(host.last(FEED, "effect").effect.text == "-9")
assert(host.last("lotj-status-bar", "vitals").view.hp.text == "91/100", "the vitals HUD still gets the packet")

host.line("A burst of chaff is released from the ship.")
host.line("A burst of chaff is released from the ship.")
local toast = host.last(FEED, "toast").toast
assert(toast.text == "Chaff released" and toast.count == 2, "a repeated event is one toast with a count")

local hides = host.count("hideWidget")
host.post(FEED, "toggleTerminal")
assert(host.count("hideWidget") == hides + 1 and host.last(FEED, "terminal").collapsed == true)
local hidden
for _, c in ipairs(host.calls) do if c[1] == "hideWidget" and c[2] == "terminal" then hidden = c end end
assert(hidden and hidden[3] == true, "hideWidget('terminal', true): the player's own choice")
assert(host.calls[#host.calls][1] == "focusPrompt", "the click returns focus to the prompt")
host.commands["lotj-feed"]("terminal")
assert(host.last(FEED, "terminal").collapsed == false)

host.session.connected = false
host.env.onDisconnect(host.session.id)
assert(host.last(FEED, "toast").toast.text == "Connection lost")
host.session.connected = true
host.env.onConnect(host.session.id)
assert(host.last(FEED, "toast").toast.text == "Connected")
local before = #host.messages[FEED]
host.line("Your fist hits a droid. (5)", "other-session")
assert(#host.messages[FEED] == before, "lines from another session are ignored")
assert(#host.sends == 0, "the feed is passive")
print("PASS: HUD-02 events become feed effects and the terminal collapses")
