-- Synthetic messages based on the community UI's public chat formats.
local chat = dofile("src/domain/chat-line.lua")
local examples = {
  {"You say 'Ready.'", "local", "You", "Ready."},
  {"You exclaim, 'Ready!'", "local", "You", "Ready!"},
  {"A pilot quietly says to you 'It\'s time.'", "local", "A pilot", "It's time."},
  {"'Report in.' you ask, in Basic.", "local", "You", "Report in."},
  {"(OSAY) A pilot says 'Hello.'", "local", "A pilot", "Hello."},
  {"CommNet 42 [Pilot] (Encrypted): Hold position", "commnet", "CommNet 42 · Pilot", "Hold position"},
  {"A comlink buzzes '(Translating channel 42) Clear'", "commnet", "CommNet 42", "Clear"},
  {"Guild{Flight}<Officer>[Pilot] ( calm ): All clear", "clan", "Pilot", "All clear"},
  {"[Incoming Transmission from Deck]", "clan", nil, "[Incoming Transmission from Deck]"},
  {"Broadcasting Network [News]: Bulletin", "broadcast", "News", "Bulletin"},
  {"Broadcasting Network [Tatoo News Service]: [*] Breaking News [*]", "broadcast", "Tatoo News Service", "[*] Breaking News [*]"},
  {"[Broadcast from Kashyyyk] Rojan campaigns for Senate.", "broadcast", "Kashyyyk", "Rojan campaigns for Senate."},
  {"(Private Signal) [Broadcast from Nar Shaddaa] Cheap spice!", "broadcast", "Nar Shaddaa", "Cheap spice!"},
  {"Broadcasting Network [Coruscant] (Private Signal): Rally at noon", "broadcast", "Coruscant", "Rally at noon"},
  {"(OOC) Pilot: Have a good one", "ooc", "Pilot", "Have a good one"},
  {"(OOC) @Pilot [Team]: Have a good one", "ooc", "@Pilot [Team]", "Have a good one"},
  {"(OOC) Pilot tells you (Cadet) 'Ready?'", "tell", "Pilot", "Ready?"},
  {"(OOC) Pilot tells you 'Ready?'", "tell", "Pilot", "Ready?"},
  {"(OOC) You tell Commander 'Ready.'", "tell", "You → Commander", "Ready."},
  {"ImmNet[Moderator]<12>: Advisory", "imm", nil, "ImmNet[Moderator]<12>: Advisory"},
}
for _, example in ipairs(examples) do
  local result = assert(chat.read(example[1]), example[1])
  assert(result.channel == example[2] and result.sender == example[3] and result.text == example[4],
    "wrong channel, sender or message: " .. example[1])
end
for _, line in ipairs({
  "", "A crate says nothing 'sealed'", "North - Main Thoroughfare", "Your Coordinates: 0 0 0",
  "(OOC) inactive", "Debug: unknown packet", "You see a sign reading 'CommNet is offline'",
}) do
  assert(chat.read(line) == nil, "classified a terminal line as chat: " .. line)
end
assert(chat.read(nil) == nil)
print("PASS: LotJ chat lines route to a single channel and terminal noise stays unclassified")

-- COMMS-04: a broadcast names where it comes from; a pirated or skill
-- broadcast carries "(Private Signal)" (HELP LEADPLANET).
assert(chat.read("(Private Signal) [Broadcast from Nar Shaddaa] Cheap spice!").private == true)
assert(chat.read("Broadcasting Network [Coruscant] (Private Signal): Rally at noon").private == true)
assert(chat.read("[Broadcast from Kashyyyk] Rojan campaigns.").private == false)
local bare = chat.read("Broadcasting Network [News]")
assert(bare.channel == "broadcast" and bare.sender == "News" and bare.text == "", "a header with no text yet")
print("PASS: broadcasts carry their source and the private-signal flag")

for _, line in ipairs({
  "[Hail from Red Fury] Approach vector clear",
  "[INTERCOM: Bridge] All hands",
  "You sign, in Lorrdian 'Wait.'",
}) do
  local result = assert(chat.read(line), line)
  assert(result.channel == "local" and result.sender == nil and result.text == line,
    "hails, intercom and sign language keep the whole line: " .. line)
end
assert(chat.read("Somebody mutters 'hi'") == nil, "unknown speech verbs are not chat")
print("PASS: hails, intercom and sign language route to Local without a sender")
