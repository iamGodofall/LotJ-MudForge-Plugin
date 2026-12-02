-- UTIL-06 · Autobuildship, through the whole plugin (fake host). Only
-- buildship runs under the game's `bot` command (HELP BOTTING).
local fake_host = dofile("tests/support/fake_host.lua")
local host = fake_host.new()
host.loadPlugin()

host.commands["lotj-bot"]("build Frame A")
assert(host.executed[1] == "bot start" and host.executed[2] == "buildship 'Frame A' hull")
host.line("You finish modifying the ship.")
assert(host.executed[3] == "buildship 'Frame A' hull")
host.line("Your hull doesn't need any more of that.")
assert(host.executed[4] == "buildship 'Frame A' circuits")
host.line("You don't have a component like that.")
assert(#host.executed == 4, "out of components: it waits for the player (take is not bottable)")
host.commands["lotj-bot"]("continue")
assert(host.executed[5] == "buildship 'Frame A' circuits")
host.line("You step away from your finished Frame A, looking very pleased.")
assert(host.executed[6] == "bot stop", "the last frame is done: bot stop")
for _, command in ipairs(host.executed) do
  assert(command == "bot start" or command == "bot stop" or command:find("^buildship "), "only buildship: " .. command)
end
print("PASS: UTIL-06 autobuildship builds frames with buildship only, under bot")
