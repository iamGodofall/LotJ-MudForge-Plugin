-- Pure domain spec for the game-line classifier (FND-05, src/domain/game-line.lua).
-- Every fixture in tests/fixtures/game_lines.tsv must land in its kind and event;
-- tests/test_game_line_regex.py checks the same lines against the verbatim
-- upstream regexes kept in the module.
local gameLine = dofile("src/domain/game-line.lua")
local classifier = gameLine.new({
  chat = dofile("src/domain/chat-line.lua"),
  flight = dofile("src/domain/flight-events.lua"),
  radar = dofile("src/domain/radar-scan.lua"),
})

local count = 0
for row in io.lines("tests/fixtures/game_lines.tsv") do
  if row:sub(1, 1) ~= "#" and row ~= "" then
    local kind, event, roomName, line = row:match("^([^\t]+)\t([^\t]+)\t([^\t]+)\t(.*)$")
    assert(kind, "bad fixture row: " .. row)
    local context = roomName ~= "-" and { roomName = roomName } or nil
    local result = classifier.classify(line, context)
    assert(result.kind == kind, ("%q: kind %s, expected %s"):format(line, tostring(result.kind), kind))
    if event ~= "-" then
      assert(result.event == event, ("%q: event %s, expected %s"):format(line, tostring(result.event), event))
    end
    assert(type(result.data) == "table", "data is always a table")
    count = count + 1
  end
end
assert(count >= 40, "fixtures were read")
print(("PASS: %d fixture lines classified into room/comms/ship/system/other"):format(count))

local function data(line, context) return classifier.classify(line, context).data end
assert(data("You enter a Lambda-class shuttle 'Red Fury'.").ship == "Red Fury")
assert(data("You step through the hatchway of a YT-1300 'Millennium Hawk'.").ship == "Millennium Hawk")
assert(data("You now follow Kyle Katarn.").target == "Kyle Katarn")
local amenity = data("Coruscant  Central & Bank [Bank]", { roomName = "Coruscant Central Bank" })
assert(amenity.room == "Coruscant  Central & Bank" and amenity.amenity == "Bank" and amenity.symbol == "B",
  "upstream room-name check ignores spaces and & codes; symbol from the upstream table")
assert(data("Turbolift Lobby [Turbolift]", { roomName = "Turbolift Lobby" }).symbol == "T")
assert(data("The door is closed.").reason == "The door is closed.")
assert(data("Han Solo says 'Punch it.'").sender == "Han Solo")
assert(data("Light Freighter 'Red Fury' 10 -20 30").x == 10)
assert(data("You must be in the cockpit or turret of a ship to do that!").kind == "rejected")
print("PASS: classified lines carry the extracted data")

-- Prompt: MudForge's `line` event marks a prompt still waiting for its newline.
local prompt = classifier.classify("<100/100hp 50/50mv>", { provisional = true })
assert(prompt.kind == "prompt" and prompt.data.text == "<100/100hp 50/50mv>")
assert(classifier.classify("<100/100hp 50/50mv>").kind == "other")
print("PASS: provisional lines are prompts")

-- Combat hook: a combat classifier plugs in ahead of everything else.
local combat = gameLine.new({
  combat = { read = function(line)
    if line:match("^Your blaster hits") then return { event = "hit", damage = 4 } end
  end },
}).classify
local hit = combat("Your blaster hits the droid.")
assert(hit.kind == "combat" and hit.event == "hit" and hit.data.damage == 4)
assert(combat("Hyperjump complete.").kind == "other", "missing parsers are skipped")
assert(combat("You exit the ship.").event == "exitShip", "mapper rules need no parser")
print("PASS: the combat hook runs first; absent parsers are skipped")

for _, value in ipairs({ nil, 42, "" }) do
  assert(classifier.classify(value).kind == "other")
end
assert(#gameLine.RULES > 10 and gameLine.RULES[1].source, "rules keep their verbatim source")
print("PASS: empty and non-string lines are other")
