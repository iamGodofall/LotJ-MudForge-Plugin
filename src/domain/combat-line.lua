-- Combat line classifier. Pure. Patterns copied verbatim from the upstream
-- LotJCommunity/LOTJ-Mudlet-Scripts combatstats.mpackage (bf6be43); the
-- trigger names are upstream's. Upstream has no kill pattern, so kills are not
-- classified. FND-05's game-line classifier delegates combat lines here.
--
-- classify(line) -> nil | event, one of:
--   { kind = "hit", weapon, verb, damage (number or nil), raw, counter }  outgoing damage
--   { kind = "miss", target }                                             your attack missed
--   { kind = "dodge", attacker, from }                                    you avoided an attack
--   { kind = "hit_taken", verb }                                          an attack hit you
-- Every event also has `source`, the upstream trigger. When several upstream
-- triggers would fire, the first kind in the order above wins.

local UPSTREAM = {
  -- combatstats.getdamagegiven (upstream lists each pattern twice).
  hit = {
    [[^Your (.*?) (misses|barely scratches|scratches|nicks|grazes|bruises|hits|injures|thrashes|wounds|mauls|decimates|devastates|maims|MUTILATES|DISEMBOWELS|MASSACRES|PULVERIZES|EVICERATES|\* OBLITERATES \*|\*\*\* ANNIHILATES \*\*\*).*?[\.|!] \((.*?)\)$]],
    [[^You attempt to counter...Your (.*?) (misses|barely scratches|scratches|nicks|grazes|bruises|hits|injures|thrashes|wounds|mauls|decimates|devastates|maims|MUTILATES|DISEMBOWELS|MASSACRES|PULVERIZES|EVICERATES|\* OBLITERATES \*|\*\*\* ANNIHILATES \*\*\*).*?[\.|!] \((.*?)\)$]],
  },
  -- combatstats.getmiss and combatstats.getdodge: these are also valid Lua
  -- patterns with the same meaning (only `.`, `.*`, captures and anchors).
  miss = {
    [[^(.*) dodges your attack.$]],
    [[^You miss (.*).$]],
  },
  dodge = {
    [[^You dodge (.*) attack.$]],
    [[^(.*) misses you.$]],
    [[^(.*) seems to move in slow motion as you swerve away from (.*) attack.$]],
    [[^Your foresight reveals (.*) next move, and you step out of the way.$]],
  },
  -- combatstats.gethit.taken: plain substrings, upstream spelling kept.
  hit_taken = {
    "nicks you", "barely scratches you", "scratches you", "grazes you", "bruises you", "hits you",
    "injures you", "wounds you", "mauls you", "thrases you", "decimates you", "devastates you", "maims you",
    "MUTILATES you", "DISEMBOWLS you", "EVISCERATES you", "MASSACRES you", "OBLITERATES you", "ANNIHILATES you",
  },
}

-- The damage verbs, in upstream alternation order, read from the pattern itself.
local VERBS = {}
for verb in (UPSTREAM.hit[1]:match("^%^Your %(%.%*%?%) %((.-)%)%.%*%?") .. "|"):gmatch("(.-)|") do
  VERBS[#VERBS + 1] = (verb:gsub("\\(.)", "%1"))
end

-- The tail after the verb: `.*?[\.|!] \((.*?)\)$` in Lua pattern terms.
local TAIL = "^.-[%.|!] %((.-)%)$"

-- Emulates `(.*?) (verb1|verb2|...)<tail>` on text after "Your ": the shortest
-- weapon first, then the first verb in upstream order, as PCRE backtracks.
local function damage(rest)
  local from = 1
  while true do
    local space = rest:find(" ", from, true)
    if not space then return nil end
    local after = rest:sub(space + 1)
    for _, verb in ipairs(VERBS) do
      if after:sub(1, #verb) == verb then
        local raw = after:sub(#verb + 1):match(TAIL)
        if raw then return rest:sub(1, space - 1), verb, raw end
      end
    end
    from = space + 1
  end
end

local function hit(line)
  local counter, rest = false, nil
  if line:sub(1, 5) == "Your " then
    rest = line:sub(6)
  elseif line:sub(1, 22) == "You attempt to counter" and line:sub(26, 30) == "Your " then
    -- The counter pattern's "..." is three regex wildcards.
    counter, rest = true, line:sub(31)
  end
  if not rest then return nil end
  local weapon, verb, raw = damage(rest)
  if not weapon then return nil end
  return { kind = "hit", source = "combatstats.getdamagegiven", weapon = weapon, verb = verb,
    raw = raw, damage = tonumber(raw), counter = counter }
end

local function classify(line)
  if type(line) ~= "string" or line == "" then return nil end
  local event = hit(line)
  if event then return event end
  for _, pattern in ipairs(UPSTREAM.miss) do
    local target = line:match(pattern)
    if target then return { kind = "miss", source = "combatstats.getmiss", target = target } end
  end
  for _, pattern in ipairs(UPSTREAM.dodge) do
    local attacker, from = line:match(pattern)
    if attacker then return { kind = "dodge", source = "combatstats.getdodge", attacker = attacker, from = from } end
  end
  for _, needle in ipairs(UPSTREAM.hit_taken) do
    if line:find(needle, 1, true) then return { kind = "hit_taken", source = "combatstats.gethit.taken", verb = needle } end
  end
  return nil
end

return { classify = classify, VERBS = VERBS, UPSTREAM = UPSTREAM }
