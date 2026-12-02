-- Deck themes (src/domain/deck-themes.lua): neutral and one per clan.
local themes = dofile("src/domain/deck-themes.lua")

do
  local list = themes.list()
  assert(#list == 7 and list[1].id == "neutral" and list[1].label == "NEUTRAL", "neutral first")
  local keys = {}
  for _, entry in ipairs(list) do keys[#keys + 1] = entry.id end
  assert(table.concat(keys, ",") == "neutral,republic,cis,raiders,durafly,jedi,merrsonn")
  for _, entry in ipairs(list) do
    local vars = themes.get(entry.id).vars
    for _, token in ipairs({ "case", "bar", "panel", "stroke", "edge", "well", "row", "paper", "cream", "amber", "note", "emote" }) do
      assert(vars[token] and vars[token]:match("^#%x%x%x%x%x%x$"), entry.id .. " sets " .. token)
    end
  end
  assert(themes.get("republic").vars.amber == "#FF6F4B", "the Republic accent is its coral")
  assert(themes.get("nope") == themes.get("neutral"))
  print("PASS: every theme sets every deck token")
end

do
  assert(themes.id("jedi") == "jedi" and themes.id("Jedi Order") == "jedi" and themes.id(" The Jedi Order ") == "jedi")
  assert(themes.id("CIS") == "cis" and themes.id("Confederacy of Independent Systems") == "cis")
  assert(themes.id("empire") == nil and themes.id(nil) == nil)
  print("PASS: a theme is found by id, label or clan name")
end
