-- UTIL-03 · Bot halt and resume, through the whole plugin (fake host).
-- HELP BOTTING: 2 hours of bot, then a 30-minute cooldown that leaves the
-- character AFK; upstream bot_resume turns AFK off before `bot start`.
local fake_host = dofile("tests/support/fake_host.lua")
local host = fake_host.new()
host.loadPlugin()

host.commands["lotj-bot"]("ponder")
assert(host.executed[1] == "bot start" and host.executed[2] == "ponder")
host.line("Botting time limit reached.")
host.line("You are now afk.")
host.line("You ponder for some time, and things seem clearer.")
assert(#host.executed == 2, "halted: nothing is sent during the cooldown")
host.line("You may now bot again.")
assert(host.executed[3] == "afk" and host.executed[4] == "bot start" and host.executed[5] == "ponder",
  "resume: afk off, bot start, then the loop")
print("PASS: UTIL-03 the bot loop halts at the limit and resumes after the cooldown")
