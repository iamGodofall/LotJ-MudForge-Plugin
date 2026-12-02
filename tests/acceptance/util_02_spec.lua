-- UTIL-02 · Study, ponder and the other HELP BOTTING skills, through the
-- whole plugin (fake host): each repeats on its own game line, pauses at
-- the bot time limit and resumes with `bot start` when the game allows.
local fake_host = dofile("tests/support/fake_host.lua")
local host = fake_host.new()
host.loadPlugin()

host.commands["lotj-bot"]("ponder")
assert(host.executed[1] == "bot start" and host.executed[2] == "ponder")
host.line("You ponder for some time, and things seem clearer.")
assert(host.executed[3] == "ponder")
host.line("Botting time limit reached.")
host.line("You ponder for some time, but fail to figure anything out.")
assert(#host.executed == 3, "paused at the time limit")
host.line("You may now bot again.")
assert(host.executed[4] == "bot start" and host.executed[5] == "ponder")
host.commands["lotj-bot"]("study a datapad")
assert(host.executed[7] == "study a datapad")
host.line("After some time studying you feel you know more.")
assert(host.executed[8] == "study a datapad")
host.commands["lotj-bot"]("loop slice terminal = You finish slicing.")
host.line("You finish slicing.")
assert(host.executed[#host.executed] == "slice terminal")
local before = #host.executed
host.commands["lotj-bot"]("loop kill droid = Dead.")
host.commands["lotj-bot"]("continue")
assert(host.executed[before + 1] == "slice terminal", "kill is refused; continue repeats the running loop")
print("PASS: UTIL-02 study, ponder and loop repeat under bot and respect its time limit")
