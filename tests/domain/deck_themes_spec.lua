-- Deck themes (src/domain/deck-themes.lua): neutral and one per clan.
local themes = dofile("src/domain/deck-themes.lua")

do
  local list = themes.list()
  assert(#list == 8 and list[1].id == "neutral" and list[1].label == "NEUTRAL", "neutral first")
  local keys, hardware = {}, {}
  for _, entry in ipairs(list) do keys[#keys + 1] = entry.id end
  assert(table.concat(keys, ",") == "neutral,empire,republic,cis,raiders,durafly,jedi,merrsonn")
  for _, entry in ipairs(list) do
    local vars = themes.get(entry.id).vars
    for _, token in ipairs({ "case", "bar", "panel", "stroke", "edge", "well", "row", "paper", "cream", "amber", "note", "emote" }) do
      assert(vars[token] and vars[token]:match("^#%x%x%x%x%x%x$"), entry.id .. " sets " .. token)
    end
    local theme = themes.get(entry.id)
    for _, token in ipairs({ "key-radius", "box-radius", "hull", "title", "holo-bg1", "holo-line", "map-top", "map-here" }) do
      assert(theme.vars[token], entry.id .. " sets " .. token)
    end
    for _, token in ipairs({ "hull-1", "hull-ink", "bezel", "scr-1", "ph", "ph-hi", "ph-glow", "soft-1" }) do
      assert(theme.pad[token], entry.id .. " pads set " .. token)
    end
    assert(not hardware[theme.hw], entry.id .. " has its own console hardware")
    hardware[theme.hw] = true
  end
  assert(themes.get("republic").vars.amber == "#FF6F4B", "the Republic accent is its coral")
  assert(themes.get("nope") == themes.get("neutral"))
  print("PASS: every theme is a whole console: tokens, hardware, map screen and pads")
end

do
  assert(themes.id("jedi") == "jedi" and themes.id("Jedi Order") == "jedi" and themes.id(" The Jedi Order ") == "jedi")
  assert(themes.id("CIS") == "cis" and themes.id("Confederacy of Independent Systems") == "cis")
  assert(themes.id("Galactic Empire") == nil and themes.id("The Galactic Empire") == "empire" and themes.id(nil) == nil)
  print("PASS: a theme is found by id, label or clan name")
end
