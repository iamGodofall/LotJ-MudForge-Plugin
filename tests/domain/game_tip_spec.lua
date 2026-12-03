-- COMMS-05: LotJ tip lines (src/domain/game-tip.lua), from tests/fixtures/game-tips.tsv.
local tip = dofile("src/domain/game-tip.lua")
local count = 0
for row in io.lines("tests/fixtures/game-tips.tsv") do
  if row:sub(1, 1) ~= "#" and row ~= "" then
    local want, line = row:match("^([^\t]*)\t(.*)$")
    local got = tip.read(line)
    assert(got == (want ~= "-" and want or nil), ("%q: %s"):format(line, tostring(got)))
    count = count + 1
  end
end
assert(count >= 9 and tip.read(nil) == nil and tip.read("\27[33mTip:\27[0m colours go") == "colours go")
print(("PASS: %d tip fixture lines"):format(count))
