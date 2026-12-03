-- DATA-02 acceptance: the opt-in reports of unknown items and ship models.
-- First install asks once, in the interface language; nothing is noted or sent
-- without consent; a radar row notes the ship model, never its own name; the
-- only way out is a pre-filled GitHub issue link the player clicks; turning
-- data_reports off clears the list. The plugin never sends anything itself.
local fake_host = dofile("tests/support/fake_host.lua")

local function printed(host, text)
  for _, call in ipairs(host.calls) do
    if call[1] == "print" and tostring(call[2]):find(text, 1, true) then return true end
  end
end

-- The player types radar; its rows are read like the cockpit's own scan.
local function scan(host, env, rows)
  env.onSend(host.session.id, "radar")
  for _, row in ipairs(rows) do host.line(row) end
end

local ROWS = { "Your Coordinates: 0 0 0", "Light Freighter 'Red Fury' 10 -20 30" }

local host = fake_host.new()
local env = host.loadPlugin()
assert(not printed(host, "Help draw the game") and host.tables["lotj-data-backlog"] == nil, "not during the login text")
host.gmcp("Char.Info", { name = "Tester" })
assert(printed(host, "Help draw the game") and not printed(host, "Ajude a desenhar"), "asked on first install, in the active language only")
assert(host.links[1].action == "lotj-data yes" and host.links[2].action == "lotj-data no")
assert(host.tables["lotj-data-backlog"].asked == true)

-- Without consent: a radar scan notes nothing, send makes no link.
host.gmcp("Room.Info", { vnum = 1201, name = "Bob's apartment", planet = "Corellia" })
scan(host, env, ROWS)
assert(#host.tables["lotj-data-backlog"].entries == 0)
local links = #host.links
host.commands["lotj-data"]("send")
assert(#host.links == links and printed(host, "reports are off"))

-- Yes (the link's command): the radar's ship model is noted, never its name.
host.commands["lotj-data"]("yes")
assert(host.tables["lotj-settings"].data_reports == true, "consent is the data_reports setting")
scan(host, env, ROWS)
local entries = host.tables["lotj-data-backlog"].entries
assert(#entries == 1 and entries[1].kind == "ship" and entries[1].name == "Light Freighter")
assert(entries[1].room == 1201 and entries[1].planet == "Corellia")
for _, value in pairs(entries[1]) do
  assert(not tostring(value):find("Red Fury", 1, true) and not tostring(value):find("Bob", 1, true))
end

-- Send: a link to a pre-filled public issue; the plugin itself sends nothing.
host.commands["lotj-data"]("send")
local link = host.links[#host.links]
assert(link.action:find("^https://github%.com/maxjonata/LotJ%-MudForge%-Plugin/issues/new%?title="))
assert(link.text == "[data report] 1 unknown thing")
for _, call in ipairs(host.calls) do
  assert(call[1] ~= "http.get" and call[1] ~= "http.post", "no HTTP from the plugin")
end
for _, sent in ipairs(host.sends) do
  assert(not sent:find("Freighter", 1, true) and not sent:find("github", 1, true), "the report never goes to the game")
end

-- Off in settings: nothing more is noted and the list is cleared.
host.commands["lotj-set"]("data_reports off")
assert(#host.tables["lotj-data-backlog"].entries == 0 and printed(host, "reports off"))
scan(host, env, ROWS)
assert(#host.tables["lotj-data-backlog"].entries == 0)

-- A later load does not ask again.
local later = fake_host.new({ tables = { ["lotj-data-backlog"] = { asked = true, entries = {} } } })
later.loadPlugin()
later.gmcp("Char.Info", { name = "Tester" })
assert(not printed(later, "Help draw the game") and #later.links == 0)
print("PASS: DATA-02 opt-in reports: consent first, model only, a link the player submits, revocable")
