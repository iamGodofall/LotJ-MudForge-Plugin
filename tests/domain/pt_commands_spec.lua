-- I18N-03: the Portuguese command words (src/domain/pt-commands.lua) against
-- the LotJ command list (docs/reference/lotj-commands.json).
local Pt = dofile("src/domain/pt-commands.lua")

local source = assert(io.open("docs/reference/lotj-commands.json")):read("*a")
-- commands: every keyword of a topic marked as a command; topics: every help keyword
-- (some commands, such as who and wear, have a help topic not marked as one).
local commands, topics = {}, {}
local starts, at = {}, 1
while true do
  local found = source:find('"topic":', at, true)
  if not found then break end
  starts[#starts + 1], at = found, found + 1
end
starts[#starts + 1] = #source + 1
for i = 1, #starts - 1 do
  local topic = source:sub(starts[i], starts[i + 1] - 1)
  local list = topic:match('"keywords": (%b[])') or ""
  for keyword in list:gmatch('"([^"]+)"') do
    topics[keyword:lower()] = true
    if topic:find('"is_command":%s*true') then commands[keyword:lower()] = true end
  end
end
assert(next(commands), "the command list was read")

do -- every target is a LotJ command; no Portuguese word is one, or the start of one
  local bad = {}
  for word, target in pairs(Pt.WORDS) do
    if #word < 2 then bad[#bad + 1] = word .. ": a single letter" end
    if not topics[target] then bad[#bad + 1] = word .. " -> " .. target .. ": not a LotJ help keyword" end
    for command in pairs(commands) do
      if command:sub(1, #word) == word then bad[#bad + 1] = word .. ": an abbreviation of " .. command end
    end
  end
  table.sort(bad)
  assert(#bad == 0, table.concat(bad, "; "))
  print("PASS: the Portuguese words are no LotJ command and stand for one")
end

do -- whole first word only, the rest kept, accents and case folded
  assert(Pt.translate("olhar") == "look")
  assert(Pt.translate("dizer Oi, tudo bem?") == "say Oi, tudo bem?")
  assert(Pt.translate("  Inventário") == "  inventory")
  assert(Pt.translate("HIPERESPAÇO") == "hyperspace")
  assert(Pt.translate("look") == nil and Pt.translate("olharr") == nil and Pt.translate("") == nil and Pt.translate(nil) == nil)
  assert(Pt.english("Sudoeste") == "southwest" and Pt.english(3) == nil)
  print("PASS: a Portuguese first word becomes the LotJ command, the rest as typed")
end

do -- I18N-04: free-text commands, in either language, give their text; the target stays apart
  local s = Pt.speech("dizer Oi, tudo bem?")
  assert(s.command == "say" and s.target == "" and s.text == "Oi, tudo bem?")
  s = Pt.speech("tell Ana vamos decolar")
  assert(s.command == "tell" and s.target == "Ana" and s.text == "vamos decolar")
  s = Pt.speech("msg Ana oi")
  assert(s.command == "tell" and s.target == "Ana" and s.text == "oi")
  assert(Pt.speech("say") == nil and Pt.speech("tell Ana") == nil and Pt.speech("olhar Ana") == nil)
  assert(Pt.speech("") == nil and Pt.speech(nil) == nil)
  for command in pairs(Pt.SPEECH) do assert(topics[command], command .. " is a LotJ help keyword") end
  print("PASS: free-text commands give their text apart from the command and target")
end
