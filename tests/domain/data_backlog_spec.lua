-- DATA-02: the opt-in backlog of unknown items and ship models (src/domain/data-backlog.lua).
-- Pure rules: what an entry keeps, what is private and never kept, and the
-- pre-filled GitHub issue links the player opens and submits by hand.
local rules = dofile("src/domain/data-backlog.lua")

-- Items: name without its condition, keywords, where it was seen.
local where = { room = 1201, planet = "Corellia" }
local entry = rules.item({ name = "A pair of combat gloves (superb)", key = "gloves" }, "equipment", where)
assert(entry.kind == "item" and entry.name == "A pair of combat gloves" and entry.keys == "gloves")
assert(entry.source == "equipment" and entry.room == 1201 and entry.planet == "Corellia")
assert(rules.item({ name = "  a   &Rred&w datapad " }, "inventory", {}).name == "a red datapad", "colour codes and spaces")
assert(rules.item({ name = "" }, "inventory", where) == nil)
assert(rules.item({}, "inventory", where) == nil)
assert(rules.item({ name = string.rep("x", 81) }, "inventory", where) == nil, "too long to be an item name")
assert(rules.item({ name = "a datapad", key = "bob@example.com" }, "inventory", where).keys == nil, "private keywords dropped")
print("PASS: an item keeps its name, keywords and where it was seen")

-- Private data is never kept: emails, passwords, tells, links, long numbers, quoted speech.
for _, text in ipairs({ "player@example.com", "your password is", "Passwd", "E-mail: x", "Bob tells you 'hi'",
  "You tell Bob 'hi'", "see https://x.y", "1234567", 'a note "meet me at 5"', "Account email" }) do
  assert(rules.private(text), text)
  assert(rules.item({ name = text }, "inventory", where) == nil, text)
end
for _, text in ipairs({ "a DL-44 heavy blaster pistol", "a Wookiee's bowcaster", "a T-21 light repeating blaster" }) do
  assert(not rules.private(text), text)
end
assert(rules.private(nil) == false and rules.private(42) == false)
print("PASS: private text is never kept")

-- Where: only a room number and a planet name, never room text.
assert(rules.where({ vnum = "1201", planet = "Corellia", name = "Bob's home", description = "x" }).room == 1201)
local w = rules.where({ vnum = 7, planet = "bob@example.com" })
assert(w.room == 7 and w.planet == nil and w.name == nil)
assert(next(rules.where(nil)) == nil and next(rules.where({ planet = 3 })) == nil)
print("PASS: where keeps only the room number and planet")

-- Ships: the model from a radar row, never the ship's own name.
assert(rules.shipModel("Light Freighter 'Red Fury' 10 -20 30") == "Light Freighter")
assert(rules.shipModel("  Z-95 Headhunter 'Bob''s ride'  1.5 2 -3 ") == "Z-95 Headhunter")
assert(rules.shipModel("(STAR) Corell 0 0 0") == nil, "a star is not a ship")
assert(rules.shipModel("Corellia 10 20 30") == nil, "a planet is not a ship")
assert(rules.shipModel("Bob says 'a b c' to you") == nil, "not coordinates")
assert(rules.shipModel("'Red Fury' 1 2 3") == nil, "no model")
assert(rules.shipModel(nil) == nil)
local ship = rules.ship("Light Freighter", "radar", where)
assert(ship.kind == "ship" and ship.name == "Light Freighter" and ship.keys == nil and ship.room == 1201)
assert(rules.ship("x@y.z", "radar", where) == nil)
print("PASS: a ship keeps its model only")

-- The backlog: unknown things once each, up to a limit.
local list = {}
assert(rules.add(list, entry) == true and #list == 1)
assert(rules.add(list, rules.item({ name = "a pair of COMBAT gloves" }, "inventory", {})) == false, "same name, any case")
assert(rules.add(list, ship) == true and #list == 2)
assert(rules.add(list, nil) == false)
assert(rules.add(list, rules.item({ name = "a datapad" }, "inventory", {}), function(kind, name)
  return kind == "item" and name == "a datapad" end) == false, "known to the local database")
local full = {}
for index = 1, rules.LIMIT do rules.add(full, rules.item({ name = "item " .. index }, "inventory", {})) end
assert(#full == rules.LIMIT and rules.add(full, rules.item({ name = "one more" }, "inventory", {})) == false)
print("PASS: each unknown thing is listed once, up to the limit")

-- One line per entry.
assert(rules.line(entry) == "- item | A pair of combat gloves | keys: gloves | seen: equipment, room 1201, Corellia")
assert(rules.line(ship) == "- ship | Light Freighter | seen: radar, room 1201, Corellia")
assert(rules.line({ kind = "item", name = "a datapad", source = "inventory" }) == "- item | a datapad | seen: inventory")
print("PASS: one readable line per entry")

-- Links: pre-filled GitHub issues, split so no URL is too long, private lines dropped.
local function decode(text) return (text:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)) end
local links = rules.issueLinks(list, "1.0.3")
assert(#links == 1)
assert(links[1].url:sub(1, #rules.ISSUES + 7) == rules.ISSUES .. "?title=")
local body = decode(links[1].url:match("&body=(.*)$"))
assert(body:find("- item | A pair of combat gloves", 1, true) and body:find("- ship | Light Freighter", 1, true))
assert(body:find("LOTJ Companion 1.0.3", 1, true))
assert(decode(links[1].url:match("title=([^&]*)")) == "[data report] 2 unknown things")
assert(not links[1].url:find(" ", 1, true), "encoded")
assert(#rules.issueLinks({}, "1") == 0)
local leaked = { { kind = "item", name = "bob@example.com", source = "inventory" }, entry }
assert(not decode(rules.issueLinks(leaked, "1")[1].url):find("example.com", 1, true), "checked again before sending")
local many = rules.issueLinks(full, "1.0.3")
assert(#many > 1)
local seen = 0
for index, link in ipairs(many) do
  assert(#link.url <= rules.URL_MAX, "short enough for GitHub")
  assert(decode(link.url):find(("(part %d/%d)"):format(index, #many), 1, true))
  local _, lines = decode(link.url):gsub("\n%- item | ", "")
  seen = seen + lines
end
assert(seen == rules.LIMIT, "every entry in some part")
print("PASS: pre-filled issue links, split and checked")

-- Messages in both languages; the consent prompt in the active language only.
for _, lang in ipairs({ "en", "pt-BR" }) do
  for key in pairs(rules.MESSAGES.en) do assert(type(rules.MESSAGES[lang][key]) == "string", lang .. " " .. key) end
end
assert(rules.message("pt-BR", "on"):find("ligado", 1, true) and rules.message("fr", "on") == rules.MESSAGES.en.on)
local pt = rules.prompt("pt-BR")
assert(#pt.lines == 1 and pt.lines[1]:find("Ajude", 1, true) and not pt.lines[1]:find("Help", 1, true))
assert(pt.yes.label == "[SIM]" and pt.no.label == "[NÃO]")
local en = rules.prompt("en")
assert(#en.lines == 1 and en.lines[1]:find("Help", 1, true) and not en.lines[1]:find("Ajude", 1, true))
assert(en.yes.label == "[YES]" and en.no.label == "[NO]")
assert(rules.prompt("fr").lines[1] == en.lines[1] and rules.prompt(nil).yes.label == "[YES]", "English otherwise")
for _, prompt in ipairs({ pt, en }) do
  assert(prompt.yes.action == "lotj-data yes" and prompt.no.action == "lotj-data no" and prompt.later:find("lotj-data", 1, true))
end
print("PASS: messages in pt-BR and en, the consent prompt in the active language")
