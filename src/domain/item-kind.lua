-- Item kinds (UI-10): what an inventory or equipment line is, so the deck's
-- lists draw an icon and a colour instead of a bare spreadsheet row. Pure.
-- kind(name, slot) -> one of KINDS: the first rule whose word appears in the
-- name wins (ammo before weapons, weapons before the clothes "light combat suit" would match),
-- else the equipment slot ("worn on head"), else "item".
-- group(kind) -> the colour group: arms, wear, supply, tech, value, misc
-- (the deck theme's --kind-<group>, src/domain/deck-themes.lua).
-- stat(field) -> the icon of a CHARACTER stat (hp, str, credits, …), or nil.

-- { kind, group, words }: a word matches whole, or with a plural "s", so
-- "pack" is found neither in "backpack" nor in "packet".
local RULES = {
  { "power", "tech", { "power cell", "powercell", "power pack", "ammo", "battery", "energy cell", "cartridge",
    "blaster pack" } },
  { "saber", "arms", { "lightsaber", "saber" } },
  { "blaster", "arms", { "blaster", "pistol", "rifle", "carbine", "bowcaster", "disruptor", "repeater",
    "slugthrower", "gun" } },
  { "explosive", "arms", { "grenade", "detonator", "explosive", "mine" } },
  { "blade", "arms", { "vibroblade", "vibroaxe", "vibro-axe", "vibrodagger", "vibroknife", "vibrosword", "vibro", "blade", "knife", "sword", "axe", "staff", "pike", "baton", "club", "dagger",
    "spear", "whip", "force pike" } },
  { "medical", "supply", { "medpac", "medkit", "bacta", "stim", "syringe", "bandage", "kolto", "medical" } },
  { "food", "supply", { "ration", "food", "meat", "bread", "fruit", "meal", "cake", "soup", "stew", "jerky" } },
  { "drink", "supply", { "canteen", "water", "juice", "ale", "wine", "flask", "bottle", "mug", "drink", "caf" } },
  { "comm", "tech", { "comlink", "transceiver", "radio", "holocomm" } },
  { "data", "tech", { "datapad", "datacard", "datadisk", "data disk", "holodisk", "disk", "holocron" } },
  { "credits", "value", { "credit", "credstick", "chit", "coin" } },
  { "crystal", "value", { "crystal", "gem", "kyber", "pearl" } },
  { "droid", "tech", { "droid" } },
  { "light", "tech", { "flashlight", "glowrod", "glow rod", "torch", "lamp", "lantern", "glowlamp" } },
  { "head", "wear", { "helmet", "helm", "hat", "cap", "hood", "visor", "goggles", "mask" } },
  { "feet", "wear", { "boots", "boot", "shoes", "sandals" } },
  { "hands", "wear", { "gloves", "glove", "gauntlets" } },
  { "belt", "wear", { "belt", "bandolier", "holster" } },
  { "cloak", "wear", { "cloak", "cape", "poncho", "robe" } },
  { "jewel", "value", { "ring", "necklace", "earring", "bracelet", "amulet", "pendant" } },
  { "armor", "wear", { "armor", "armour", "vest", "plate", "breastplate", "suit", "jacket", "tunic", "shirt",
    "coat", "uniform", "pants", "trousers", "jumpsuit", "flightsuit" } },
  { "bag", "misc", { "backpack", "pack", "bag", "pouch", "sack", "satchel", "case", "crate", "container", "box" } },
  { "tool", "tech", { "toolkit", "tool", "spanner", "hydrospanner", "wrench", "cutter", "kit", "scanner",
    "binoculars", "macrobinoculars", "lockpick" } },
  { "card", "tech", { "keycard", "card", "key", "id" } },
}

-- Equipment slots ("worn on head", "wielded", …) for names no rule knows.
local SLOTS = {
  { "wield", "blaster" }, { "head", "head" }, { "feet", "feet" }, { "hands", "hands" }, { "waist", "belt" },
  { "about", "cloak" }, { "body", "armor" }, { "legs", "armor" }, { "arms", "armor" }, { "back", "bag" },
  { "finger", "jewel" }, { "neck", "jewel" }, { "wrist", "jewel" }, { "ears", "jewel" }, { "light", "light" },
}

local GROUPS, KINDS = { item = "misc" }, { "item" }
for _, rule in ipairs(RULES) do
  if not GROUPS[rule[1]] then KINDS[#KINDS + 1] = rule[1] end
  GROUPS[rule[1]] = rule[2]
end

-- has(text, word): word as a whole word of text, or its plural (both lower case).
local function has(text, word)
  local at = 1
  while true do
    local first, last = text:find(word, at, true)
    if not first then return false end
    local before, after = text:sub(first - 1, first - 1), text:sub(last + 1, last + 1)
    if after == "s" then after = text:sub(last + 2, last + 2) end
    if not before:match("%w") and not after:match("%w") then return true end
    at = first + 1
  end
end

local function kind(name, slot)
  local text = " " .. tostring(name or ""):lower():gsub("%s*%b()%s*$", "")
  for _, rule in ipairs(RULES) do
    for _, word in ipairs(rule[3]) do
      if has(text, word) then return rule[1] end
    end
  end
  local where = tostring(slot or ""):lower()
  for _, pair in ipairs(SLOTS) do
    if where:find(pair[1], 1, true) then return pair[2] end
  end
  return "item"
end

local function group(name) return GROUPS[name] or "misc" end

-- The CHARACTER stats: score fields and attribute names, each with its icon and group.
local STATS = {
  name = { "name", "misc" }, race = { "race", "misc" }, align = { "align", "misc" }, hp = { "hp", "arms" },
  mv = { "mv", "supply" }, credits = { "credits", "value" }, bank = { "bank", "value" },
  weight = { "weight", "wear" }, status = { "status", "misc" }, mind = { "mind", "supply" },
  speaking = { "speaking", "tech" },
  str = { "str", "arms" }, dex = { "dex", "supply" }, con = { "con", "arms" }, int = { "int", "tech" },
  wis = { "wis", "tech" }, cha = { "cha", "value" }, lck = { "lck", "value" }, frc = { "frc", "tech" },
}

-- stat(field) -> icon, group (nil for a field with none).
local function stat(field)
  local entry = STATS[tostring(field or ""):lower()]
  if entry then return entry[1], entry[2] end
  return nil
end

return { kind = kind, group = group, stat = stat, KINDS = KINDS, GROUP_NAMES = { "arms", "wear", "supply", "tech", "value", "misc" } }
