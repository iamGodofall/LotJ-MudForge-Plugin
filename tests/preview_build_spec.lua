-- The deck preview builder (scripts/dev/preview/build.lua) renders the real
-- deck page and runs every fixture through the real deck use case.
local written = {}
local realWrite = io.write
io.write = function(text) written[#written + 1] = text end
local realArg = arg
arg = { "ground", "helm", "docked", "empty" }
dofile("scripts/dev/preview/build.lua")
io.write, arg = realWrite, realArg

local out = table.concat(written)
assert(out:sub(1, 9) == '{"fixture', "a JSON object")
assert(out:find('id=\\"lotj-term-out\\"', 1, true), "the page holds the own terminal")
for _, title in ipairs({ "Ground · Docking Bay 94", "Helm · in space, target locked", "Helm · docked, hull low", "Empty · first login" }) do
  assert(out:find(title, 1, true), title)
end
assert(out:find('"event":"tag"', 1, true) and out:find('"event":"term.reset"', 1, true) and out:find('"event":"view"', 1, true))
assert(out:find('"speed":{"max":250,"value":120}', 1, true), "the helm fixture reaches the throttle")
-- Every console opens in the preview: the deck's own deckTheme message per theme (DECK-20).
local themes = dofile("src/domain/deck-themes.lua")
for _, id in ipairs(themes.ORDER) do
  local hw = themes.get(id).hw
  assert(out:find('"' .. id .. '":{"event":"deckTheme","hw":"' .. hw .. '","id":"' .. id .. '"', 1, true),
    id .. " is in the preview with its " .. hw .. " hardware")
end
print("PASS: the preview builder renders the deck and runs every fixture")
