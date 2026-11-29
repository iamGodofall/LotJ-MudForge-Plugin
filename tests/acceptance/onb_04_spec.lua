-- ONB-04 acceptance: datanet, changes, mail and note lines become links that
-- send their command; with clickable_links off the line stays as it came.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
local trigger
for _, item in ipairs(host.triggers) do
  if item.options and item.options.name == "lotj-game-links" then trigger = item end
end
assert(trigger and trigger.regex and trigger.pattern == "^", "one regex trigger sees every line")
local function line(text) return trigger.callback({ [0] = "" }, text, {}, text) end

assert(line("Nothing here") == nil and #host.links == 0, "plain lines are kept")
assert(line("Visit haven:/news/ and \"Old Net\":/a/") == false, "the line is hidden and reprinted")
local link = host.links[1]
assert(link.text == "Visit haven:/news/ and \"Old Net\":/a/" and link.action == "datanet haven:/news/")
assert(link.options.style.underline == true and link.options.hint == "datanet haven:/news/")
assert(link.options.menu[2]['datanet "Old Net":/a/'] == 'send:datanet "Old Net":/a/', "every address in the menu")

assert(line("( 12) Fixed hyperdrive on Kuat by Admin") == false and host.links[2].action == "changes 12")
assert(host.links[2].options.menu == nil, "one command, no menu")
line("ID | SENDER | RECIPIENT | SUBJECT")
assert(line("7 | Bob | Kira | Cargo run") == false and host.links[3].action == "mail read 7")
line("")
line("ID | FROM | TO | SUBJECT")
assert(line("2 | Ana | All | Meeting") == false and host.links[4].action == "note read 2")

host.commands["lotj-set"]("clickable_links off")
assert(line("Visit haven:/news/") == nil and #host.links == 4, "switched off")
assert(#host.sends == 0, "nothing is sent until the player clicks")
print("PASS: ONB-04 datanet, changes, mail and note lines are clickable")
