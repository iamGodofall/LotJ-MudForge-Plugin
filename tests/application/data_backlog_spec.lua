-- DATA-02: the opt-in backlog use case (src/application/data-backlog.lua).
-- Nothing is noted or sent without consent; refusing or revoking clears the list.
local rules = dofile("src/domain/data-backlog.lua")
local Backlog = dofile("src/application/data-backlog.lua")

local function make(options)
  options = options or {}
  local rec = { printed = {}, links = {}, saved = {}, consent = options.consent or false, lang = options.lang or "en" }
  rec.stored = options.stored
  rec.app = Backlog.new({
    rules = rules, version = "1.0.3",
    load = function() return rec.stored end,
    save = function(state) rec.saved[#rec.saved + 1] = state; rec.stored = state; return true end,
    consent = function() return rec.consent end,
    setConsent = function(on) rec.consent = on; rec.app.consentChanged(on) end,
    known = options.known,
    locale = function() return rec.lang end,
    print = function(text) rec.printed[#rec.printed + 1] = text end,
    link = function(label, action, hint) rec.links[#rec.links + 1] = { label = label, action = action, hint = hint } end,
  })
  return rec
end

local function printedText(rec) return table.concat(rec.printed, "\n") end
local INVENTORY = { inventory = { { name = "a durasteel toolkit", key = "toolkit" } },
  equipment = { { slot = "worn on hands", name = "A pair of combat gloves", key = "gloves" } } }

-- First install: the question, once, in the active language only.
local rec = make()
assert(rec.app.start() == true)
assert(printedText(rec):find("Help draw the game", 1, true) and not printedText(rec):find("Ajude", 1, true))
assert(#rec.printed == 1, "one line, not two languages")
assert(rec.links[1].action == "lotj-data yes" and rec.links[2].action == "lotj-data no")
assert(rec.stored.asked == true, "asked once")
local again = make({ stored = rec.stored })
assert(again.app.start() == false and #again.printed == 0, "not asked again")
assert(make({ consent = true }).app.start() == false, "already said yes in settings")
local pt = make({ lang = "pt-BR" })
pt.app.start()
assert(printedText(pt):find("Ajude a desenhar", 1, true) and not printedText(pt):find("Help", 1, true))
assert(pt.links[1].label == "[SIM]" and pt.links[2].label == "[NÃO]")
print("PASS: the consent question is asked once, in the active language")

-- Without consent nothing is noted, and send makes no link.
rec = make()
rec.app.room({ vnum = 1201, planet = "Corellia" })
rec.app.character(INVENTORY)
rec.app.line("Light Freighter 'Red Fury' 10 -20 30")
assert(#rec.saved == 0 and rec.app.count() == 0)
rec.app.command("send")
assert(#rec.links == 0 and printedText(rec):find("reports are off", 1, true))
print("PASS: without consent nothing is noted or sent")

-- Yes: inventory, equipment and radar ship models are noted with where they were seen.
rec = make({ known = function(kind, name) return kind == "item" and name == "a durasteel toolkit" end })
rec.app.command("yes")
assert(rec.consent == true and rec.stored.asked == true and printedText(rec):find("reports on", 1, true))
rec.app.room({ vnum = "1201", planet = "Corellia", name = "Bob's apartment", description = { "Bob's things" } })
rec.app.character(INVENTORY)
rec.app.line("Light Freighter 'Red Fury' 10 -20 30")
rec.app.line("Bob tells you 'my email is bob@example.com'")
rec.app.character(nil)
rec.app.character({ inventory = false, equipment = false }) -- tabs not loaded yet
assert(rec.app.count() == 2, "the known toolkit is skipped")
local stored = rec.stored.entries
assert(stored[1].name == "A pair of combat gloves" and stored[1].source == "equipment" and stored[1].room == 1201)
assert(stored[2].kind == "ship" and stored[2].name == "Light Freighter" and stored[2].source == "radar")
for _, entry in ipairs(stored) do
  for _, value in pairs(entry) do
    local text = tostring(value)
    assert(not text:find("Bob", 1, true) and not text:find("Red Fury", 1, true) and not text:find("@", 1, true))
  end
end
local saves = #rec.saved
rec.app.character(INVENTORY)
assert(#rec.saved == saves, "nothing new, nothing saved")
print("PASS: with consent, unknown items and ship models are noted without private data")

-- list and send: lines, then pre-filled issue links the player opens.
rec.printed = {}
rec.app.command("list")
assert(rec.printed[1] == "- item | A pair of combat gloves | keys: gloves | seen: equipment, room 1201, Corellia")
rec.app.command("  SEND ")
assert(#rec.links == 1 and rec.links[1].action:find(rules.ISSUES, 1, true) == 1)
assert(rec.links[1].label == "[data report] 2 unknown things" and rec.links[1].hint)
rec.app.command("")
assert(rec.printed[#rec.printed] == "reports on · 2 noted · lotj-data on | off | list | send | clear")
rec.app.command({ "clear" })
assert(rec.app.count() == 0 and #rec.stored.entries == 0 and rec.printed[#rec.printed] == "the list was cleared.")
rec.app.command("list")
assert(rec.printed[#rec.printed] == "nothing noted yet.")
local links = #rec.links
rec.app.command("send")
assert(#rec.links == links and rec.printed[#rec.printed] == "nothing noted yet.")
rec.app.command("maybe")
assert(rec.printed[#rec.printed]:find("unknown option", 1, true))
print("PASS: list, send, status and clear")

-- Revoking (command or the data_reports setting) stops noting and clears the list.
rec.app.character(INVENTORY)
assert(rec.app.count() == 1)
rec.app.command("off")
assert(rec.consent == false and rec.app.count() == 0 and #rec.stored.entries == 0)
assert(printedText(rec):find("reports off", 1, true))
rec.app.character(INVENTORY)
assert(rec.app.count() == 0)
print("PASS: revoking consent stops noting and clears the list")

-- No: nothing lost, the question is answered, messages in Portuguese.
rec = make({ lang = "pt-BR" })
rec.app.start()
rec.app.command("não")
assert(rec.consent == false and rec.stored.asked == true and printedText(rec):find("relatos desligados", 1, true))
rec.app.command("sim")
assert(rec.consent == true and printedText(rec):find("relatos ligados", 1, true))
print("PASS: answers in Portuguese, refusing loses nothing")

-- A saved list survives a reload; an old or broken save is ignored.
local reloaded = make({ consent = true, stored = { asked = true, entries = { { kind = "item", name = "a datapad", source = "inventory" } } } })
assert(reloaded.app.count() == 1)
assert(make({ stored = { entries = "broken" } }).app.count() == 0)
print("PASS: the list is kept between sessions")
