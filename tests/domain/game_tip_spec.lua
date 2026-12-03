-- COMMS-05: LotJ tip lines (src/domain/game-tip.lua), from tests/fixtures/game-tips.tsv.
local tip = dofile("src/domain/game-tip.lua")
local ESC = string.char(27)
local count = 0
for row in io.lines("tests/fixtures/game-tips.tsv") do
  if row:sub(1, 1) ~= "#" and row ~= "" then
    local want, line = row:match("^([^\t]*)\t(.*)$")
    local got = tip.read((line:gsub("\\27", ESC)))
    assert(got == (want ~= "-" and want or nil), ("%q: %s"):format(line, tostring(got)))
    count = count + 1
  end
end
assert(count >= 12 and tip.read(nil) == nil and tip.read(ESC .. "[33mTip:" .. ESC .. "[0m colours go") == "colours go")
print(("PASS: %d tip fixture lines, the live recurring hint included"):format(count))
