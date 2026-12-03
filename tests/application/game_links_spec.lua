-- Clickable game lines (src/application/game-links.lua, ONB-04).
local rules = dofile("src/domain/game-links.lua")
local application = dofile("src/application/game-links.lua")

local on, shown = true, {}
local app = application.new({
  rules = rules,
  setting = function(key) assert(key == "clickable_links"); return on end,
  show = function(line, commands) shown[#shown + 1] = { line = line, commands = commands } end,
})

assert(app.read("Plain text") == false and #shown == 0)
assert(app.read("Read haven:/news/ now") == true)
assert(shown[1].line == "Read haven:/news/ now" and shown[1].commands[1] == "datanet haven:/news/")
assert(app.read("Costs $5 at haven:/shop/") == false, "a $ would be read as a colour code: left alone")
assert(app.read(42) == false)

assert(app.read("ID | SENDER | RECIPIENT | SUBJECT") == false, "the header itself is not a link")
assert(app.read("12 | Bob | Kira | Meet me") == true and shown[#shown].commands[1] == "mail read 12")
assert(app.read("13 | Ana | Kira | Again") == true and shown[#shown].commands[1] == "mail read 13")
assert(app.read("You have 2 messages.") == false, "a non-row ends the list")
assert(app.read("14 | Ana | Kira | Late") == false, "rows after the list are plain")

assert(app.read("ID | FROM | TO | SUBJECT") == false)
assert(app.read("3 | Ana | All | changes 9 notes") == true and #shown[#shown].commands == 1
  and shown[#shown].commands[1] == "note read 3", "a row gives only its read command")

on = false
local before = #shown
assert(app.read("Read haven:/news/ now") == false and #shown == before, "switched off")
assert(app.read("4 | Ana | All | Hi") == false)
on = true
assert(app.read("5 | Ana | All | Hi") == false, "turning it off forgot the list")
print("PASS: lines become links while clickable_links is on; mail and note rows follow their header")

do -- the deck's RP LOG reads the same commands per line, without printing anything
  local on = true
  local shown = 0
  local links = dofile("src/application/game-links.lua").new({ rules = dofile("src/domain/game-links.lua"),
    setting = function() return on end, show = function() shown = shown + 1 end })
  assert(links.commands("( 12) Fixed hyperdrive on Kuat by Admin")[1] == "changes 12")
  assert(links.commands("Nothing here") == nil)
  links.commands("ID | SENDER | RECIPIENT | SUBJECT")
  assert(links.commands("7 | Bob | Kira | Cargo run")[1] == "mail read 7", "rows after a header")
  assert(links.commands("A $Rcoloured$n haven:/news/")[1] == "datanet haven:/news/", "the RP LOG link has no colour-code problem")
  on = false
  assert(links.commands("( 12) Fixed hyperdrive on Kuat by Admin") == nil, "clickable_links off")
  assert(shown == 0, "commands() prints nothing")
  print("PASS: game links read a line's commands for the deck")
end
