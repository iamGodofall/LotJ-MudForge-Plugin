-- ROOM-02 acceptance: the room panel lists the lines under the exits line;
-- a right-click choice (mudforge.showMenu → menuselect) prefills a command
-- that has a help source. The listing parse is documented in
-- docs/research/room-02-listing.md.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
host.gmcp("Room.Info", { vnum = 8, name = "Cantina", exits = { "north" } })
for _, line in ipairs({ "Cantina", "Smoke hangs over the bar.", "Exits: north.",
  "A Bith musician is standing here.", "Kyle Katarn is sitting here.", "<20hp 10bp 20mv>" }) do
  host.line(line)
end
local room = host.last("lotj-room-panel", "room").room
assert(#room.entities == 2 and room.entities[2] == "Kyle Katarn is sitting here.")
local reference = io.open("docs/reference/lotj-commands.json"):read("*a")
for _, action in ipairs(room.actions) do
  assert(reference:find('"topic": "' .. action.help .. '"', 1, true), "menu command without source: " .. action.id)
end

local menuselect = assert(host.events["lotj-room-panel"].menuselect, "menuselect handler")
local before = #host.calls
menuselect({ id = "consider:2" })
local prefilled
-- The deck is on: its CMD line is the command line the player sees.
for _, m in ipairs(host.messages["lotj-deck"] or {}) do
  if m.event == "prefill" then prefilled = m.text end
end
assert(prefilled == "consider ", "the command is prefilled for the player to finish")
assert(#host.sends == 0, "nothing is sent from the menu")
menuselect({ id = "quit:1" })
menuselect(nil)
assert(#host.sends == 0)
assert(io.open("docs/research/room-02-listing.md"), "listing parse documented")
print("PASS: ROOM-02 entity list with a right-click menu of sourced commands")
