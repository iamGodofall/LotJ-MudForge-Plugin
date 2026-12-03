-- UI-10: item kinds for the deck's list icons (src/domain/item-kind.lua).
local kinds = dofile("src/domain/item-kind.lua")
local icons = dofile("src/adapters/ui/lotj-icons.lua")

-- Live names (tests/fixtures/character) and typical LotJ gear.
local cases = {
  { "A duraplast combat helmet (superb)", nil, "head" },
  { "A pair of camouflage combat gloves (superb)", nil, "hands" },
  { "An academy-issue light combat suit (superb)", nil, "armor" },
  { "A simple leather holster (Full)", nil, "belt" },
  { "A bulky field backpack (superb)", nil, "bag" },
  { "A military-grade comlink", nil, "comm" },
  { "A portable datapad", nil, "data" },
  { "A small flashlight", nil, "light" },
  { "a DL-44 heavy blaster pistol", nil, "blaster" },
  { "a blaster power pack", nil, "power" },
  { "a green-bladed lightsaber", nil, "saber" },
  { "a vibroblade", nil, "blade" },
  { "a thermal detonator", nil, "explosive" },
  { "a medpac", nil, "medical" },
  { "a ration bar", nil, "food" },
  { "a canteen of water", nil, "drink" },
  { "a hydrospanner", nil, "tool" },
  { "a credit chip", nil, "credits" },
  { "a kyber crystal", nil, "crystal" },
  { "an astromech droid", nil, "droid" },
  { "a security keycard", nil, "card" },
  { "a silver ring", nil, "jewel" },
  { "a hooded cloak", nil, "cloak" }, -- whole words: "hooded" is not "hood"
  { "a hood and cloak", nil, "head" }, -- the first rule wins: hood before cloak
  { "two blasters", nil, "blaster" },
  { "Something strange", "worn on feet", "feet" },
  { "Something strange", "wielded", "blaster" },
  { "Something strange", nil, "item" },
  { nil, nil, "item" },
  { "a packet", nil, "item" }, -- "pack" only at a word start
}
for _, case in ipairs(cases) do
  local got = kinds.kind(case[1], case[2])
  assert(got == case[3], ("%s / %s: %s, expected %s"):format(tostring(case[1]), tostring(case[2]), got, case[3]))
end
print("PASS: item kinds from LotJ item names and equipment slots")

-- Every kind has a group and an icon; every stat icon exists.
for _, name in ipairs(kinds.KINDS) do
  assert(icons.icons[name], "no icon for kind " .. name)
  local g = kinds.group(name)
  local known = false
  for _, other in ipairs(kinds.GROUP_NAMES) do known = known or other == g end
  assert(known, name .. " has no colour group")
end
assert(kinds.group("nonsense") == "misc")
for _, field in ipairs({ "name", "race", "align", "hp", "mv", "credits", "bank", "weight", "status", "mind",
  "speaking", "Str", "dex", "con", "int", "wis", "cha", "lck", "frc" }) do
  local icon, g = kinds.stat(field)
  assert(icon and icons.icons[icon] and g, "stat " .. field .. " has an icon and a group")
end
assert(kinds.stat("nothing") == nil and kinds.stat(nil) == nil)
assert(icons.credit:find("CC BY 3.0", 1, true) and icons.size == 512)
for name, body in pairs(icons.icons) do
  assert(body:match("^<[%a]") and not body:find("<script", 1, true), name .. " is SVG markup")
end
print("PASS: every kind and stat has an icon and a colour group; icons are credited")

-- Every deck theme gives every colour group a list colour with 3:1 contrast on
-- the row it is drawn on (WCAG non-text contrast).
do
  local themes = dofile("src/domain/deck-themes.lua")
  for _, id in ipairs(themes.ORDER) do
    local vars = themes.get(id).vars
    for _, g in ipairs(kinds.GROUP_NAMES) do
      local colour = vars["kind-" .. g]
      assert(colour and colour:match("^#%x%x%x%x%x%x$"), id .. " has --kind-" .. g)
      local ratio = themes.contrast(colour, vars.row)
      assert(ratio >= 3, ("%s --kind-%s %s on row %s: %.2f:1"):format(id, g, colour, vars.row, ratio))
    end
  end
  assert(math.abs(themes.contrast("#FFFFFF", "#000000") - 21) < 0.01)
  print("PASS: every theme's list colours reach 3:1 on its rows")
end

-- The kit hands the icon set only to pages that ask for it.
do
  local load_env = dofile("tests/support/load_env.lua")
  local kit = load_env("src/adapters/ui/lotj-ui-kit.lua", setmetatable({}, { __index = _G }))()
  assert(not kit.page({ body = "", icons = true }):find("LotjIconSet=", 1, true), "no set registered: nothing")
  kit.icons(icons)
  local page = kit.page({ body = "", icons = true })
  assert(page:find("var LotjIconSet={", 1, true) and page:find([["blaster":"]], 1, true), "icons = true embeds the set")
  assert(not kit.page({ body = "" }):find("LotjIconSet=", 1, true), "other pages stay light")
  assert(page:find(".ico.kind-arms{color:var(--kind-arms,", 1, true), "kit CSS colours icons by group")
  print("PASS: pages built with icons = true carry the icon set")
end
