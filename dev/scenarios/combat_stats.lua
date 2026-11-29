-- HUD-03: combat lines and HP drops fill the comms hub Stats tab. Scenarios
-- share one plugin run, so the checks compare against the counts before.
return { name = "combat stats: hits, misses, dodges and damage taken", run = function(t)
  local function stats()
    local message = t.last("lotj-comms-hub", "combatStats")
    return message and message.stats or { damageDealt = 0, attacks = 0, misses = 0, dodges = 0, hitsTaken = 0, damageTaken = 0 }
  end
  t.gmcp("Char.Vitals", { hp = 100, maxHp = 100 })
  local before = stats()
  t.line("Your blaster bolt hits a stormtrooper. (42)")
  t.line("You miss the bounty hunter.")
  t.line("You dodge a stormtrooper's attack.")
  t.line("A stormtrooper's blaster bolt hits you.")
  t.gmcp("Char.Vitals", { hp = 88 })
  local after = stats()
  t.eq(after.damageDealt - before.damageDealt, 42, "damage dealt")
  t.eq(after.attacks - before.attacks, 2, "a hit and a miss are attacks")
  t.eq(after.misses - before.misses, 1, "misses")
  t.eq(after.dodges - before.dodges, 1, "dodges")
  t.eq(after.hitsTaken - before.hitsTaken, 1, "hits taken")
  t.eq(after.damageTaken - before.damageTaken, 12, "damage taken from HP drops")
  t.check(after.avgDamage ~= "0" and after.accuracy:find("%%$"), "averages filled")
  t.eq(#t.sends(), 0, "statistics are passive")
end }
