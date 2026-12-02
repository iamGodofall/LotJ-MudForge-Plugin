-- COMMS-02 acceptance: comlink channel and code are kept per Char.Info.name,
-- saved per world (FND-06) and shown on the Comms Hub's Comlinks tab.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
local HUB = "lotj-comms-hub"
host.line("You tune a wrist comlink to channel 55.")
assert(host.tables["lotj-comlinks"] == nil, "nothing stored before Char.Info names the character")

host.gmcp("Char.Info", { name = "Kira" })
host.line("You tune a wrist comlink to channel 55.")
host.line("You set a wrist comlink to encryption code 9.")
assert(host.tables["lotj-comlinks"].Kira["a wrist comlink"].channel == 55)
assert(host.tables["lotj-comlinks"].Kira["a wrist comlink"].encryption == 9)
assert(host.last(HUB, "comlinks") == nil, "the page is not ready yet")
host.post(HUB, "ready")
local shown = host.last(HUB, "comlinks")
assert(shown and shown.rows[1].name == "a wrist comlink" and shown.rows[1].encryption == 9, "sent once the page is ready")
host.line("<worn on wrist>   a cheap comlink (Channel: 3) (Code: 1)")
assert(#host.last(HUB, "comlinks").rows == 2, "equipment lines are stored too")

host.commands["comlinks"]("note cheap squad")
local printed
for _, call in ipairs(host.calls) do
  if call[1] == "print" and call[2] == "LOTJ comlinks · nota em a cheap comlink: squad" then printed = true end
end
assert(printed, "the comlinks command prints its result")

host.gmcp("Char.Info", { name = "Rex" })
assert(#host.last(HUB, "comlinks").rows == 0, "another character starts empty")

for _, call in ipairs(host.calls) do
  if call[1] == "saveTable" or call[1] == "loadTable" then
    assert(call[2]:find("^lotj%-") and call[4] == nil and (call[1] == "saveTable" or call[3] == nil), "per world, never global")
  end
end
-- Char.Info is a login: the status probes (score, practice...) are game-state's, not the comlinks'.
local PROBES = { score = true, inventory = true, equipment = true, practice = true }
for _, sent in ipairs(host.sends) do assert(PROBES[sent], "nothing else is sent to the game") end

-- Restart: the same world brings Kira's comlinks back.
local next = fake_host.new({ tables = host.tables })
next.loadPlugin()
next.post(HUB, "ready")
next.gmcp("Char.Info", { name = "Kira" })
local rows = next.last(HUB, "comlinks").rows
assert(#rows == 2 and rows[2].channel == 55 and rows[1].note == "squad", "load/save round-trips")
print("PASS: COMMS-02 comlinks per character, saved per world, on the Comms Hub")
