-- Event feed rules (src/domain/event-feed.lua, HUD-02): combat and system
-- events become effects (damage numbers, a hurt flash, toasts) without spam.
local feed = dofile("src/domain/event-feed.lua")
local combat = dofile("src/domain/combat-line.lua")

local function one(line) return feed.combat(combat.classify(line)) end

local effect = one("Your blaster bolt hits a stormtrooper. (42)")
assert(effect.type == "number" and effect.tone == "dealt" and effect.text == "42")
effect = one("Your blaster bolt misses a stormtrooper. (0)")
assert(effect.text == "0" and effect.tone == "dealt", "upstream counts a 0 'misses' as a hit given")
assert(feed.combat({ kind = "hit", raw = "lots" }).text == "lots", "non-numeric damage shows as the game wrote it")
assert(feed.combat({ kind = "hit" }).text == "?")
effect = one("You miss the bounty hunter.")
assert(effect.type == "number" and effect.tone == "miss" and effect.text == "MISS")
effect = one("A gamorrean guard misses you.")
assert(effect.type == "number" and effect.tone == "dodge" and effect.text == "DODGE")
effect = one("A stormtrooper's blaster bolt hits you.")
assert(effect.type == "flash" and effect.tone == "hurt")
assert(feed.combat(nil) == nil and feed.combat({ kind = "other" }) == nil)

-- HP drops become a damage-taken number; healing and bad values do not.
effect = feed.hpDrop(100, 88)
assert(effect.type == "number" and effect.tone == "taken" and effect.text == "-12")
assert(feed.hpDrop(88, 95) == nil and feed.hpDrop(nil, 5) == nil and feed.hpDrop(5, "x") == nil)
assert(feed.hpDrop(5, 5) == nil)

-- Flight events (upstream lines, flight-events.lua) become toasts.
assert(feed.flight("launch").text == "Launched" and feed.flight("launch").tone == "system")
assert(feed.flight("hyperjump").text == "Hyperjump complete")
assert(feed.flight("hyperReady").text == "Hyperspace calculations complete")
assert(feed.flight("chaff").text == "Chaff released" and feed.flight("chaffClear").text == "Chaff cleared")
assert(feed.flight("leftShip").text == "You left the ship")
assert(feed.flight("nope") == nil and feed.flight(nil) == nil)

-- toast(last, toast, now, nextKey): a repeat within the window counts up on the same key.
local first = feed.toast(nil, feed.flight("chaff"), 1000, 1)
assert(first.key == 1 and first.count == 1 and first.text == "Chaff released" and first.at == 1000)
local again = feed.toast(first, feed.flight("chaff"), 1000 + feed.REPEAT_MS - 1, 2)
assert(again.key == 1 and again.count == 2 and again.at == 1000 + feed.REPEAT_MS - 1 and first.count == 1)
local late = feed.toast(again, feed.flight("chaff"), again.at + feed.REPEAT_MS, 3)
assert(late.key == 3 and late.count == 1, "after the window a new toast")
local other = feed.toast(late, feed.flight("launch"), late.at, 4)
assert(other.key == 4 and other.count == 1, "another text is another toast")
assert(feed.toast(other, nil, 0, 5) == nil)
print("PASS: event feed turns combat and flight events into effects without repeats")
