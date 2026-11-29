-- Combat line classifier (src/domain/combat-line.lua): every fixture line in
-- tests/fixtures/combat-lines.tsv classifies as the upstream PCRE does in
-- tests/test_combat_regex_fixtures.py.
local combat = dofile("src/domain/combat-line.lua")

local function split(raw)
  local out, start = {}, 1
  while true do
    local at = raw:find("\t", start, true)
    out[#out + 1] = raw:sub(start, (at or 0) - 1)
    if not at then return out end
    start = at + 1
  end
end

local function captures(event)
  if event.kind == "hit" then return { event.weapon, event.verb, event.damage } end
  if event.kind == "miss" then return { event.target } end
  if event.kind == "dodge" then return { event.attacker, event.from } end
  return { event.verb }
end

local count = 0
for raw in io.lines("tests/fixtures/combat-lines.tsv") do
  raw = raw:gsub("%s+$", "") -- CRLF checkouts
  if raw ~= "" and raw:sub(1, 1) ~= "#" then
    local cols = split(raw)
    local kind, line = cols[1], cols[2]
    local event = combat.classify(line)
    if kind == "none" then
      assert(event == nil, "should not classify: " .. line)
    else
      assert(event and event.kind == kind, ("%s: expected %s, got %s"):format(line, kind, event and event.kind or "nil"))
      local got, i = captures(event), 0
      for index = 3, #cols do
        if cols[index] ~= "" then
          i = i + 1
          assert(tostring(got[i]) == cols[index], ("%s: capture %d = %s"):format(line, i, tostring(got[i])))
        end
      end
      assert(got[i + 1] == nil, line .. ": extra capture")
      count = count + 1
    end
  end
end
assert(count >= 15, "fixtures loaded")

-- Damage is a number; counters are flagged; a non-numeric damage capture stays nil.
local hit = combat.classify("Your blaster bolt hits a stormtrooper. (42)")
assert(hit.damage == 42 and hit.counter == false and hit.source == "combatstats.getdamagegiven")
assert(combat.classify("You attempt to counter...Your fist hits a droid. (3)").counter == true)
local odd = combat.classify("Your blaster bolt hits a stormtrooper. (lots)")
assert(odd.kind == "hit" and odd.damage == nil and odd.raw == "lots")

-- Upstream order: the shortest weapon wins, then the first verb in the upstream list.
hit = combat.classify("Your hits misses a droid. (5)")
assert(hit.weapon == "hits" and hit.verb == "misses")
assert(combat.classify("Your blaster hitsx a droid. (5)").verb == "hits", "verbs are not word-bounded upstream")

-- Kinds carry their upstream trigger; verbs come from the upstream pattern itself.
assert(combat.classify("You miss a droid.").source == "combatstats.getmiss")
assert(combat.classify("A droid misses you.").source == "combatstats.getdodge")
assert(combat.classify("A droid hits you.").source == "combatstats.gethit.taken")
assert(#combat.VERBS == 21 and combat.VERBS[20] == "* OBLITERATES *" and combat.VERBS[21] == "*** ANNIHILATES ***")

-- Bad input never classifies.
assert(combat.classify(nil) == nil and combat.classify(5) == nil and combat.classify("") == nil)
print("PASS: combat lines classify like upstream combatstats")
