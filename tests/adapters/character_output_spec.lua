-- Character output (src/adapters/text/character-output.lua), on the answers
-- recorded live on LotJ (tests/fixtures/character; the email line replaced).
local out = dofile("src/adapters/text/character-output.lua")

local function fixture(name)
  local lines = {}
  for line in io.lines("tests/fixtures/character/" .. name .. ".txt") do lines[#lines + 1] = (line:gsub("\r$", "")) end
  return lines
end

do
  assert(out.keyword("A pair of camouflage combat gloves (superb)") == "gloves")
  assert(out.keyword("A duraplast combat helmet") == "helmet" and out.keyword("Dovar's blaster") == "blaster")
  assert(out.keyword("A military-grade comlink") == "comlink" and out.keyword("datapad") == "datapad")
  local items = out.inventory(fixture("inventory"))
  assert(#items == 3 and items[1].name == "A military-grade comlink" and items[1].key == "comlink" and items[1].count == 1)
  assert(items[3].name == "A small flashlight" and items[3].count == 2, "(2) is a count")
  assert(#out.inventory({ "You are carrying:", "     Nothing." }) == 0 and #out.inventory(nil) == 0)
  print("PASS: inventory lists items with a keyword and a count")
end

do
  local worn = out.equipment(fixture("equipment"))
  assert(#worn == 5 and worn[1].slot == "worn on head" and worn[1].name == "A duraplast combat helmet")
  assert(worn[1].condition == "superb" and worn[1].key == "helmet" and worn[4].condition == "Full" and worn[4].key == "holster")
  assert(#out.equipment({ "<held>   " }) == 0)
  print("PASS: equipment lists slots, items and their condition")
end

do
  local s = out.score(fixture("score"))
  assert(s.name == "Testchar the Hutt" and s.race == "Hutt" and s.align == "Neutral")
  assert(s.hp == 1600 and s.maxHp == 1600 and s.move == 1000 and s.maxMove == 1000)
  assert(#s.stats == 8 and s.stats[1].name == "STR" and s.stats[1].value == "21" and s.stats[7].value == "??")
  assert(#s.classes == 11 and s.classes[1].name == "combat" and s.classes[1].level == "1" and s.classes[4].max == "1")
  assert(s.classes[4].name == "bounty hunting" and s.classes[11].name == "force" and s.classes[11].level == "???")
  assert(s.credits == 100000 and s.bank == 0 and s.weight == 14 and s.maxWeight == 600)
  assert(s.position == "You are standing." and s.mental == "You feel great." and s.speaking == "Huttese")
  for key, value in pairs(s) do assert(not tostring(value):find("@"), "no email: " .. key) end
  print("PASS: score gives vitals, stats, class levels, money and status (never the email)")
end

do
  local w = out.who(fixture("who"))
  assert(#w.sections == 3 and w.sections[1].title == "Roleplay Council Members" and #w.sections[1].people == 2)
  assert(w.sections[2].title == "Immortal Staff" and w.sections[2].people[1].text == "[Co-Owner]        Rojan Q'Del")
  assert(w.online == 66 and w.notes[1]:find("66 players online"))
  assert(#w.sections[3].people == 1 and w.sections[3].title == "Immortal Announcements")
  assert(#out.who({ "loose line" }).notes == 0)
  print("PASS: who lists its sections and the players online")
end

do -- DECK-21: the name after the 18-column rank field, the word TELL and LOOK take
  local w = out.who(fixture("who"))
  local names = {}
  for _, section in ipairs(w.sections) do
    for _, person in ipairs(section.people) do names[#names + 1] = person.name or "-" end
  end
  assert(table.concat(names, ",") == "Tesslin,Dovar,Rojan,Telestrial,Walldo,-", table.concat(names, ","))
  assert(w.sections[3].people[1].name == nil, "an announcement names nobody")
  local loose = out.who({ "---[ Players ]---", "Short", "[Rank]           x lowercase", "Pilot             Han Solo the smuggler" })
  local people = loose.sections[1].people
  assert(people[1].name == nil and people[1].text == "Short" and people[2].name == nil and people[3].name == "Han")
  print("PASS: who names each player for the TELL and LOOK keys")
end
