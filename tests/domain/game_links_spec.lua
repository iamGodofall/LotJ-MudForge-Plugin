-- Clickable game lines (src/domain/game-links.lua, ONB-04). Patterns from upstream
-- lotj-mudlet-ui src/triggers/datanet-links and src/triggers/extras/clickable_*.
local links = dofile("src/domain/game-links.lua")

local function same(actual, expected, label)
  assert(#actual == #expected, label .. ": " .. #actual .. " commands")
  for i = 1, #expected do assert(actual[i] == expected[i], label .. ": " .. tostring(actual[i])) end
end

same(links.scan("Read more at haven:/news/today/ please."), { "datanet haven:/news/today/" }, "word prefix")
same(links.scan([[See "Republic Archives":/history/ and ";Old Net':/x/]]), { 'datanet "Republic Archives":/history/', "datanet :/x/" }, "quoted; a broken quote links the bare path")
same(links.scan("Try ';Hidden Net':/a_b/1 now"), { "datanet ';Hidden Net':/a_b/1" }, "semicolon quote")
same(links.scan("root at :/index and two: a:/b c:/d"), { "datanet :/index", "datanet a:/b", "datanet c:/d" }, "several")
same(links.scan("url http://example.com and a:/x//y"), { "datanet a:/x" }, "no // paths")
same(links.scan("( 12) Fixed bug on Kuat by Admin"), { "changes 12" }, "changes list")
same(links.scan("(123) Something on today by Bob"), { "changes 123" }, "no spaces")
same(links.scan("Type 'changes 42' to read it."), { "changes 42" }, "changes N")
same(links.scan("Changes   7 posted"), { "changes 7" }, "capital and spaces")
same(links.scan("Nothing to click here"), {}, "plain")
same(links.scan("Changes are coming"), {}, "no number")
same(links.scan(nil), {}, "not text")

assert(links.header("ID | SENDER | RECIPIENT | SUBJECT") == "mail read ")
assert(links.header("ID  |  FROM  |  TO  |  SUBJECT  ") == "note read ")
assert(links.header("ID | WHO | TO | SUBJECT") == nil and links.header(nil) == nil)
assert(links.row("12 | Bob | Kira | Meet at the cantina", "mail read ") == "mail read 12")
assert(links.row("3|Ana|All| Hello", "note read ") == "note read 3")
assert(links.row("not a row", "mail read ") == nil and links.row("", "mail read ") == nil)
assert(links.row(nil, "mail read ") == nil)
print("PASS: datanet, changes, mail and note lines give their commands")
