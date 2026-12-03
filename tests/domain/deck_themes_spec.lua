-- Deck themes (src/domain/deck-themes.lua): one console per Star Wars culture.
local themes = dofile("src/domain/deck-themes.lua")

do
  local list = themes.list()
  assert(#list == 18 and list[1].id == "neutral" and list[1].label == "NEUTRAL", "neutral first")
  local keys, hardware, fonts = {}, {}, {}
  for _, entry in ipairs(list) do
    keys[#keys + 1] = entry.id
    assert(entry.lore and #entry.lore > 20 and #entry.swatch == 3, entry.id .. " has its lore and a swatch")
    assert(entry.suggested == false, "nothing suggested without a clan")
    local theme = themes.get(entry.id)
    for _, token in ipairs({ "case", "bar", "panel", "stroke", "edge", "well", "row", "paper", "cream", "amber", "note", "emote" }) do
      assert(theme.vars[token] and theme.vars[token]:match("^#%x%x%x%x%x%x$"), entry.id .. " sets " .. token)
    end
    for _, token in ipairs({ "key-radius", "box-radius", "hull", "title", "holo-bg1", "holo-line", "map-top", "map-here" }) do
      assert(theme.vars[token], entry.id .. " sets " .. token)
    end
    for _, token in ipairs({ "hull-1", "hull-ink", "bezel", "scr-1", "ph", "ph-hi", "ph-glow", "soft-1" }) do
      assert(theme.pad[token], entry.id .. " pads set " .. token)
    end
    -- The pads carry the console's holo map screen too: the floating holomap draws in it.
    for _, token in ipairs({ "holo-bg1", "holo-bg2", "holo-edge", "holo-ink", "holo-dim", "holo-line", "holo-hi", "holo-trail",
      "map-top", "map-edge", "map-here" }) do
      assert(theme.pad[token] == theme.vars[token], entry.id .. " pads carry " .. token)
    end
    assert(not hardware[theme.hw], entry.id .. " has its own console hardware")
    hardware[theme.hw] = true
    fonts[theme.vars.title] = true
  end
  assert(table.concat(keys, ","):find("^neutral,republic,jedi,cis,empire,rebel,mandalorian,hutt,sith"))
  local distinct = 0
  for _ in pairs(fonts) do distinct = distinct + 1 end
  assert(distinct >= 12, "most cultures have their own title typeface")
  assert(themes.get("nope") == themes.get("neutral"))
  print("PASS: every theme is a whole console: hardware, typeface, colours, map screen and pads")
end

do -- by id, label or the clan it was made for
  assert(themes.id("jedi") == "jedi" and themes.id("Jedi Order") == "jedi" and themes.id(" The Jedi Order ") == "jedi")
  assert(themes.id("CIS") == "cis" and themes.id("Separatist") == "cis" and themes.id("Confederacy of Independent Systems") == "cis")
  assert(themes.id("Lorellian Raiders") == "raiders" and themes.id("Durafly") == "durafly" and themes.id("Merr-Sonn Munitions") == "merrsonn")
  assert(themes.id("empire") == "empire" and themes.id("tatooine") == nil and themes.id(nil) == nil)
  print("PASS: a theme is found by id, label or clan name")
end

do -- a clan gets the console whose lore its name resembles
  local cases = {
    ["The Galactic Republic"] = "republic", ["A Neutral Government"] = "neutral", ["Lorellian Raiders"] = "raiders",
    ["Galactic Empire"] = "empire", ["Rebel Alliance"] = "rebel", ["Clan Ordo of Mandalore"] = "mandalorian",
    ["Desilijic Kajidic"] = "hutt", ["The Sith Order"] = "sith", ["Black Sun"] = "blacksun",
    ["Royal House of Naboo"] = "naboo", ["Mon Calamari Navy"] = "moncal", ["The First Order"] = "firstorder",
    ["Kuat Drive Yards Shipyards"] = "durafly", ["BlasTech Arms"] = "merrsonn", ["Trade Federation"] = "cis",
    ["Smugglers' Alliance"] = "neutral", ["Some Clan"] = "neutral",
    ["Kessel Mining Consortium"] = "mining", ["Bracca Scrap Crew"] = "salvage", ["Rimward Repair Workshop"] = "salvage",
  }
  for clan, want in pairs(cases) do assert(themes.suggest(clan) == want, clan .. " -> " .. themes.suggest(clan)) end
  assert(themes.suggest(nil) == "neutral" and themes.suggest("  ") == "neutral")
  local marked = 0
  for _, entry in ipairs(themes.list("The Jedi Order")) do if entry.suggested then marked = marked + 1; assert(entry.id == "jedi") end end
  assert(marked == 1, "the list marks the clan's console")
  print("PASS: a clan is offered the console its lore resembles")
end

do -- each corner's radius, from box-radius, so inner boxes can follow the shell (concentric corners)
  local want = {
    hutt = { "40px", "40px", "4px", "4px" }, cis = { "24px", "4px", "24px", "4px" },
    moncal = { "36px", "12px", "36px", "12px" }, jedi = { "14px", "14px", "14px", "14px" },
    empire = { "0px", "0px", "0px", "0px" }, raiders = { "3px", "1px", "4px", "2px" },
  }
  for id, r in pairs(want) do
    local vars = themes.get(id).vars
    assert(vars["r-tl"] == r[1] and vars["r-tr"] == r[2] and vars["r-br"] == r[3] and vars["r-bl"] == r[4],
      id .. ": corners " .. tostring(vars["r-tl"]) .. " " .. tostring(vars["r-tr"]) .. " " .. tostring(vars["r-br"]) .. " " .. tostring(vars["r-bl"]))
  end
  assert(themes.get("hutt").vars["r-min"] == "4px" and themes.get("jedi").vars["r-min"] == "14px", "the smallest corner too")
  for _, id in ipairs(themes.ORDER) do assert(themes.get(id).vars["r-tl"], id .. " has its corners") end
  print("PASS: every console names each corner's radius")
end

do -- UI-01: the keyboard focus ring reads on every console (WCAG 2.2: 3:1 against what it sits on)
  local function lum(hex)
    local function ch(i)
      local v = tonumber(hex:sub(i, i + 1), 16) / 255
      return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * ch(2) + 0.7152 * ch(4) + 0.0722 * ch(6)
  end
  local function ratio(a, b)
    local x, y = lum(a), lum(b)
    if x < y then x, y = y, x end
    return (x + 0.05) / (y + 0.05)
  end
  for _, id in ipairs(themes.ORDER) do
    local vars = themes.get(id).vars
    local ring = vars["focus-ring"]
    assert(type(ring) == "string" and ring:match("^#%x%x%x%x%x%x$"), id .. " names its focus ring")
    for _, under in ipairs({ "panel", "well", "bar" }) do
      assert(ratio(ring, vars[under]) >= 3, ("%s: ring %s on %s %s is %.2f:1"):format(id, ring, under, vars[under], ratio(ring, vars[under])))
    end
  end
  assert(themes.get("neutral").vars["focus-ring"] == "#FFE7B0", "a dark console rings in its own cream")
  print("PASS: every console's focus ring reads on its panels, wells and bars")
end

do -- I18N-02: list(clan, t) names and lore by key (theme.<id>, theme.<id>.lore), the English as default
  local Themes = dofile("src/domain/deck-themes.lua")
  local PT = dofile("src/domain/locale-pt-BR.lua")
  local function t(key, _, default) return PT[key] or default end
  local list = Themes.list(nil, t)
  assert(list[1].id == "neutral" and list[1].label == "NEUTRO" and list[1].lore:find("^Cargueiro corelliano"), list[1].label)
  assert(Themes.list()[1].label == "NEUTRAL", "without t, the English")
  for _, key in ipairs(Themes.ORDER) do assert(PT["theme." .. key] and PT["theme." .. key .. ".lore"], key) end
  print("PASS: deck theme names and lore in pt-BR")
end
