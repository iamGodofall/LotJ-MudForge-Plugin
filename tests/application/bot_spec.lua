-- Bot use case (src/application/bot.lua) with recording ports.
local rules = dofile("src/domain/bot.lua")
local Bot = dofile("src/application/bot.lua")

local function make(online)
  local rec = { sends = {}, notes = {} }
  rec.app = Bot.new({ rules = rules,
    send = function(command) rec.sends[#rec.sends + 1] = command; return online ~= false end,
    report = function(text) rec.notes[#rec.notes + 1] = text end })
  return rec
end

local PRACTICE = {
  "------------------------------------Skills ------------------------------------",
  "                 aid  20%              research  95%             first aid  20%",
  "To see a shorter practice list, type PRACTICE <class name>.",
}

do -- research: bot start, practice, then each skill under 90%
  local rec = make()
  rec.app.line("ignored before any loop")
  assert(rec.app.start("research") == true)
  assert(rec.sends[1] == "bot start" and rec.sends[2] == "practice")
  rec.app.line("Health: 100%  Movement: 100%")
  for _, line in ipairs(PRACTICE) do rec.app.line(line) end
  assert(rec.sends[3] == "research aid", "research is 95%: the queue starts with aid")
  rec.app.line("You finish your studies and feel much more skilled.")
  assert(rec.sends[4] == "research aid", "again after a success")
  rec.app.line("You can't learn any more about that from books!")
  assert(rec.sends[5] == "research first aid", "next when books can't help")
  rec.app.line("You are interrupted and fail to finish your studies...")
  rec.app.line("You study for hours on end, but fail to gather any knowledge.")
  assert(#rec.sends == 5, "an interruption pauses the loop")
  assert(rec.app.status():find("paused"))
  assert(rec.app.continue() == true and rec.sends[6] == "research first aid")
  rec.app.line("Go learn it the hard way, sissy.")
  assert(not rec.app.running() and rec.notes[#rec.notes]:find("nothing left"), "the queue ran out")
  print("PASS: autoresearch reads practice and works through the skills under 90%")
end

do -- an empty queue ends at once
  local rec = make()
  rec.app.start("research")
  rec.app.line(PRACTICE[1]); rec.app.line("            research  95%"); rec.app.line(PRACTICE[3])
  assert(not rec.app.running() and #rec.sends == 2)
  print("PASS: nothing under 90% ends the research loop")
end

do -- study and ponder repeat on their own lines; the bot time limit pauses and resumes
  local rec = make()
  assert(rec.app.start("study a datapad") == true and rec.sends[1] == "bot start" and rec.sends[2] == "study a datapad")
  rec.app.line("After some time studying you feel you know more.")
  assert(rec.sends[3] == "study a datapad")
  rec.app.line("You ponder for some time, and things seem clearer.")
  assert(#rec.sends == 3, "a ponder line is not a study line")
  rec.app.line("Botting time limit reached.")
  rec.app.line("You study it for some time, but fail to learn anything about it.")
  assert(#rec.sends == 3, "paused at the time limit")
  rec.app.line("You may now bot again.")
  assert(rec.sends[4] == "bot start" and rec.sends[5] == "study a datapad", "bot start again, then the loop")
  rec.app.line("You may now bot again.")
  assert(#rec.sends == 5, "resume only after a pause")
  local st = rec.app.state()
  assert(st.kind == "study" and st.paused == false and st.step == "study a datapad", "state() for the AUTO panel")
  assert(rec.app.stop() == true and not rec.app.running() and rec.sends[#rec.sends] == "bot stop", "STOP clears the game's bot flag")
  local count = #rec.sends
  assert(rec.app.stop() == false and #rec.sends == count, "nothing running: nothing sent")
  assert(rec.app.state() == nil)
  local ponder = make()
  ponder.app.start("ponder")
  ponder.app.line("You ponder for some time, but fail to figure anything out.")
  assert(ponder.sends[2] == "ponder" and ponder.sends[3] == "ponder")
  print("PASS: study and ponder repeat; the bot time limit pauses and resumes them")
end

do -- loop: any allowed skill with the player's done line
  local rec = make()
  assert(rec.app.start("loop makearmor vest = You finish the armor.") == true)
  assert(rec.sends[2] == "makearmor vest")
  rec.app.line("  You finish the armor.  ")
  assert(rec.sends[3] == "makearmor vest")
  assert(rec.app.start("loop kill droid = You win.") == false, "kill is not a bot skill")
  assert(rec.app.start("loop makearmor vest") == false and rec.app.start("loop = x") == false)
  print("PASS: loop repeats an allowed skill on the line the player names")
end

do -- usage, status and offline
  local rec = make()
  assert(rec.app.start("dance") == false and rec.app.start(nil) == false and rec.app.start("study") == false)
  assert(rec.app.status() == nil and rec.app.continue() == false)
  assert(#rec.sends == 0 and rec.notes[1]:find("use: lotj%-bot"))
  local offline = make(false)
  assert(offline.app.start("ponder") == false and not offline.app.running())
  print("PASS: lotj-bot explains itself and starts nothing offline")
end

do -- UTIL-03: the cooldown sets AFK; resuming turns it off before bot start (upstream bot_resume)
  local rec = make()
  rec.app.line("You are now afk.") -- no loop yet: AFK is still tracked
  rec.app.start("ponder")
  rec.app.line("Botting time limit reached.")
  rec.app.line("You are now afk.")
  rec.app.line("You may now bot again.")
  local n = #rec.sends
  assert(rec.sends[n - 2] == "afk" and rec.sends[n - 1] == "bot start" and rec.sends[n] == "ponder", "afk, bot start, ponder")
  rec.app.line("You are no longer afk.")
  rec.app.line("Botting time limit reached.")
  rec.app.line("You may now bot again.")
  assert(rec.sends[#rec.sends - 1] == "bot start" and rec.sends[#rec.sends - 2] ~= "afk", "not AFK: no afk toggle")
  rec.app.line("Botting time limit reached.")
  rec.app.line("You must turn off AFK first! Type AFK to toggle it off.")
  rec.app.line("You may now bot again.")
  assert(rec.sends[#rec.sends - 2] == "afk", "the refusal line also means AFK")
  assert(rec.app.afk() == false, "the afk sent at resume turns it off")
  rec.app.line("You are now afk.")
  assert(rec.app.afk() == true)
  print("PASS: resuming after the bot cooldown turns AFK off first")
end

do -- UTIL-06: lotj-bot build <ship>[, <ship>...] — buildship only, under bot
  local rec = make()
  assert(rec.app.start("build Frame A, Frame B") == true)
  assert(rec.sends[1] == "bot start" and rec.sends[2] == "buildship 'Frame A' hull")
  rec.app.line("You finish modifying the ship.")
  assert(rec.sends[3] == "buildship 'Frame A' hull")
  rec.app.line("Your hull doesn't need any more of that.")
  assert(rec.sends[4] == "buildship 'Frame A' circuits", "next part, never a drop")
  rec.app.line("You don't have a component like that.")
  assert(#rec.sends == 4 and rec.app.state().paused, "no take: HELP BOTTING allows only buildship")
  assert(rec.notes[#rec.notes]:find("circuits", 1, true))
  rec.app.continue()
  assert(rec.sends[5] == "buildship 'Frame A' circuits")
  rec.app.line("You step away from your finished Frame A, looking very pleased.")
  assert(rec.sends[6] == "buildship 'Frame B' circuits", "the next ship keeps the part")
  assert(rec.app.state().step == "buildship 'Frame B' circuits")
  rec.app.line("You don't see a ship like that nearby to work on.")
  assert(not rec.app.running() and rec.sends[7] == "bot stop", "queue done: bot stop")
  assert(rec.app.start("build") == false and rec.app.start("build  , ") == false)
  print("PASS: build cycles the parts and the ships with buildship only")
end
