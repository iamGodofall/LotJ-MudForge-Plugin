-- HAIL destinations (ROOM-06, src/domain/hail.lua): the answer to a bare
-- `hail` as clickable places. Pure.
local hail = dofile("src/domain/hail.lua")

local function lines(path)
  local out = {}
  for line in io.lines(path) do out[#out + 1] = line end
  return out
end
local function names(list)
  local out = {}
  for i, place in ipairs(list) do out[i] = place.name end
  return table.concat(out, ",")
end

do -- the table of HELP HAIL: "NAME - what it is for"
  local got = hail.parse(lines("tests/fixtures/hail/help-hail.txt"))
  assert(names(got.places) == "Spaceport,Workshop,Refinery,Library,Hospital,Bank,Hotel,Locker", names(got.places))
  assert(got.places[1].go == "spaceport" and got.places[4].note == "Takes you to a nearby library for RESEARCH.")
  assert(#got.notes == 0)
  print("PASS: HELP HAIL's table gives one place per row, with its note")
end

do -- a header, a comma list, columns, a cost line and duplicates
  local got = hail.parse({ "", "You may hail a taxi to the following locations:",
    "  Spaceport, Library, Hotel", "Coronet Hospital    Bank    Library", "A ride costs 20 credits.", "Health: 100%  Movement: 100%" },
    function(line) return line:match("^Health:") ~= nil end)
  assert(names(got.places) == "Spaceport,Library,Hotel,Coronet Hospital,Bank", names(got.places))
  assert(got.places[4].go == "coronet hospital")
  assert(#got.notes == 1 and got.notes[1] == "A ride costs 20 credits.", "a sentence is a note, the header is dropped")
  print("PASS: comma lists and columns are places; sentences are notes")
end

do -- a refusal is a note and no place
  local got = hail.parse({ "You must be outside to hail a taxi." })
  assert(#got.places == 0 and got.notes[1] == "You must be outside to hail a taxi.")
  assert(hail.parse({ "Taxi service is closed (strike)" }).notes[1] == "Taxi service is closed (strike)", "not a place name")
  assert(#hail.parse(nil).places == 0 and #hail.parse({ 42 }).places == 0)
  print("PASS: a refusal is shown as a note")
end

do -- which sent commands ask for the list, and the command a place sends
  assert(hail.isList("hail") and hail.isList("  HAIL  ") and hail.isList("Hail"))
  assert(not hail.isList("hail library") and not hail.isList("hailing") and not hail.isList(nil))
  assert(hail.command({ go = "coronet hospital" }) == "hail coronet hospital")
  assert(hail.command(nil) == nil and hail.command({ go = "" }) == nil)
  print("PASS: a bare hail asks for the list; a place sends hail <place>")
end
