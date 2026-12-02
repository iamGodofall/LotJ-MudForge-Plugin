-- Bot rules (src/domain/bot.lua): what LotJ lets a client automate (HELP
-- BOTTING) and the game lines each loop answers to (lotj-mudlet-ui).
local bot = dofile("src/domain/bot.lua")

do -- only the skills HELP BOTTING lists may be automated
  for _, verb in ipairs({ "buildship", "decrypt_file", "develop", "encrypt_file", "makearmor", "ponder",
    "research", "secure", "slice", "study" }) do
    assert(bot.allowed(verb .. " something"), verb)
  end
  assert(bot.allowed("  Research  blasters") and bot.allowed("PONDER"))
  assert(not bot.allowed("kill droid") and not bot.allowed("") and not bot.allowed(nil) and not bot.allowed("researchx"))
  print("PASS: only the skills HELP BOTTING lists may be automated")
end

do -- the research queue: practice cells under 90%, research itself first
  local queue = bot.researchQueue({
    "------------------------------------Skills ------------------------------------",
    "                 aid  20%                   beg  95%             first aid  20%",
    "            research  40%          ship systems  90%",
    "------------------------------------Weapons------------------------------------",
    "            blasters  20%          vibro-blades  89%  ",
    "To see a shorter practice list, type PRACTICE <class name>.",
  })
  assert(#queue == 5, "aid, first aid, research, blasters, vibro-blades")
  assert(queue[1] == "research" and queue[2] == "aid" and queue[3] == "first aid" and queue[5] == "vibro-blades")
  assert(#bot.researchQueue({}) == 0 and #bot.researchQueue(nil) == 0)
  print("PASS: research queue holds every skill under 90%, research first")
end

do -- what a line means to a loop (exact lines from lotj-mudlet-ui triggers)
  assert(bot.reading("research", "You finish your studies and feel much more skilled.") == "again")
  assert(bot.reading("research", "You study for hours on end, but fail to gather any knowledge.") == "again")
  assert(bot.reading("research", "You can't learn any more about that from books!") == "next")
  assert(bot.reading("research", "Go learn it the hard way, sissy.") == "next")
  assert(bot.reading("research", "You are interrupted and fail to finish your studies...") == "interrupted")
  assert(bot.reading("study", "After some time studying you feel you know more.") == "again")
  assert(bot.reading("study", "Copyover recovery complete.") == "again")
  assert(bot.reading("ponder", "Copyover recovery complete.") == "again" and bot.reading("research", "Copyover recovery complete.") == "again",
    "a copyover interrupts any skill: every loop restarts it")
  assert(bot.reading("ponder", "You ponder for some time, and things seem clearer.") == "again")
  assert(bot.reading("ponder", "You study for hours on end, but fail to gather any knowledge.") == nil, "another loop's line")
  assert(bot.reading("loop", "Botting time limit reached.") == "halt")
  assert(bot.reading("study", "You may now bot again.") == "resume")
  assert(bot.reading("research", "Ana waves.") == nil and bot.reading("research", nil) == nil)
  print("PASS: each loop knows its game lines, and every loop the bot time limit")
end

do -- UTIL-03: AFK lines (upstream extras/afk, extras/not_afk) for every loop kind
  local bot = dofile("src/domain/bot.lua")
  assert(bot.reading("ponder", "You are now afk.") == "afk")
  assert(bot.reading("study", "You must turn off AFK first! Type AFK to toggle it off.") == "afk")
  assert(bot.reading("loop", "You are no longer afk.") == "notAfk")
  print("PASS: AFK lines are read in every loop")
end

do -- UTIL-06: buildship lines (LotJCommunity Autobuildship 2.0 triggers)
  local bot = dofile("src/domain/bot.lua")
  assert(bot.reading("build", "Your hull doesn't need any more of that.") == "nextPart")
  assert(bot.reading("build", "Your weapons doesn't need any of that.") == "nextPart")
  assert(bot.reading("build", "You finish modifying the ship.") == "again")
  assert(bot.reading("build", "Where to begin? It all looks so complex...") == "again")
  assert(bot.reading("build", "You don't have a component like that.") == "noComponent")
  assert(bot.reading("build", "You don't see a ship like that nearby to work on.") == "shipDone")
  assert(bot.reading("build", "You step away from your finished X-Wing, looking pleased.") == "shipDone")
  assert(bot.reading("study", "Your hull doesn't need any more of that.") == nil, "only the build loop reads them")
  assert(bot.nextPart("hull") == "circuits" and bot.nextPart("circuits") == "weapons")
  assert(bot.nextPart("weapons") == "engines" and bot.nextPart("engines") == "hull")
  print("PASS: buildship lines and the part order")
end
