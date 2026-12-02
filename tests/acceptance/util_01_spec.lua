-- UTIL-01 · Autoresearch, through the whole plugin (fake host). HELP BOTTING
-- allows research only under the game's `bot` command, which is sent first.
local fake_host = dofile("tests/support/fake_host.lua")
local host = fake_host.new()
host.loadPlugin()

host.commands["lotj-bot"]("research")
assert(host.executed[1] == "bot start" and host.executed[2] == "practice", "bot start, then the practice list")
for _, line in ipairs({
  "------------------------------------Skills ------------------------------------",
  "                 aid  20%              research  95%          ship systems  40%",
  "To see a shorter practice list, type PRACTICE <class name>.",
}) do host.line(line) end
assert(host.executed[3] == "research aid", "the first skill under 90%")
host.line("You can't learn any more about that from books!")
assert(host.executed[4] == "research ship systems", "books can't help: the next skill")
host.line("You finish your studies and feel much more skilled.")
assert(host.executed[5] == "research ship systems")
host.commands["lotj-bot"]("status")
host.commands["lotj-bot"]("stop")
host.line("You finish your studies and feel much more skilled.")
assert(#host.executed == 6 and host.executed[6] == "bot stop", "stopped: bot stop, then nothing more is sent")
print("PASS: UTIL-01 autoresearch works through the skills under 90% under bot")
