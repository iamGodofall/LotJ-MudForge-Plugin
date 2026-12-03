-- Player colours (src/domain/ui-colors.lua, UI-12): action key colours and
-- text colours over the deck theme, kept readable in every theme.
local themes = dofile("src/domain/deck-themes.lua")
local colors = dofile("src/domain/ui-colors.lua").new(themes)

-- merge: only known ids with "#RRGGBB" values survive; lower case is upper-cased.
local saved = colors.merge({ keys = { amber = "#00ff00", blue = "red", nope = "#123456" },
  text = { paper = "#FFFFFF", note = 5, other = "#000000" } })
assert(saved.keys.amber == "#00FF00" and saved.keys.blue == nil and saved.keys.nope == nil)
assert(saved.text.paper == "#FFFFFF" and saved.text.note == nil and saved.text.other == nil)
local empty = colors.merge("junk")
assert(next(empty.keys) == nil and next(empty.text) == nil)
print("PASS: saved colours keep only known ids and real hex values")

-- vars(theme, saved): with nothing saved the keys keep their built-in shades.
local base = themes.get("neutral").vars
local plain = colors.vars(base, colors.merge(nil))
assert(plain["key-amber-1"] == "#FFDB80" and plain["key-amber-2"] == "#FF9E1F" and plain["key-amber-3"] == "#B25905"
  and plain["key-amber-glow"] == "#FF9E1F73", "default amber = the deck CSS")
for _, key in ipairs(colors.KEYS) do
  for _, suffix in ipairs({ "1", "2", "3", "glow" }) do assert(plain["key-" .. key.id .. "-" .. suffix], key.id .. suffix) end
end
assert(plain.paper == base.paper and plain.row == base.row, "theme vars pass through")
assert(base["key-amber-1"] == nil, "the theme table itself is not changed")
print("PASS: no saved colours: the deck looks as before")

-- A chosen key colour: middle shade, lighter top, darker bottom, a glow; the
-- dark label stays readable (4.5:1) on it, so a too-dark pick is lightened.
local chosen = colors.vars(base, colors.merge({ keys = { blue = "#C080FF", red = "#200000" } }))
assert(chosen["key-blue-2"] == "#C080FF" and chosen["key-blue-glow"] == "#C080FF73")
assert(themes.contrast(chosen["key-blue-1"], "#FFFFFF") < themes.contrast("#C080FF", "#FFFFFF"), "top shade lighter")
assert(themes.contrast(chosen["key-blue-3"], "#000000") < themes.contrast("#C080FF", "#000000"), "bottom shade darker")
assert(chosen["key-red-2"] ~= "#200000" and themes.contrast(colors.LABEL, chosen["key-red-2"]) >= 4.5, "too dark: lightened")
print("PASS: a chosen key colour gets its shades and stays readable")

-- Text colours: an override replaces the theme var; too little contrast with
-- the theme's rows and wells is fixed, in every theme (light themes too).
for _, id in ipairs(themes.ORDER) do
  local vars = themes.get(id).vars
  local out = colors.vars(vars, colors.merge({ text = { paper = "#7F7F7F", note = "#808080", cream = vars.row, emote = "#FFFFFF" } }))
  for _, field in ipairs(colors.TEXT) do
    for _, under in ipairs({ "row", "well" }) do
      local ratio = themes.contrast(out[field.id], vars[under])
      assert(ratio >= 4.5, ("%s %s on %s: %.2f"):format(id, field.id, under, ratio))
    end
  end
end
local fine = colors.vars(base, colors.merge({ text = { paper = "#FFFFFF" } }))
assert(fine.paper == "#FFFFFF", "a readable pick is kept as it is")
print("PASS: text colours stay at 4.5:1 on rows and wells in every theme")

-- view(theme, saved): one row per colour with its value, default and changed mark.
local view = colors.view(base, colors.merge({ keys = { green = "#00AA00" }, text = { note = "#FFFFFF" } }))
assert(#view.keys == #colors.KEYS and #view.text == #colors.TEXT)
assert(view.keys[3].id == "green" and view.keys[3].value == "#00AA00" and view.keys[3].changed == true and view.keys[3].default == "#33D966")
assert(view.keys[1].changed == false and view.keys[1].value == "#FF9E1F")
local note
for _, row in ipairs(view.text) do if row.id == "note" then note = row end end
assert(note.value == "#FFFFFF" and note.default == base.note and note.changed)
assert(view.changed == 2)
print("PASS: the colour view lists every colour")

do -- every theme's own text colours reach 4.5:1 on its rows and wells (live 2026-12-03: --note in neutral was 3.5:1)
  for _, id in ipairs(themes.ORDER) do
    local base = themes.get(id).vars
    local out = colors.vars(base, colors.merge(nil))
    for _, item in ipairs(colors.TEXT) do
      local colour = out[item.id]
      if colour then
        for _, bg in ipairs({ "row", "well" }) do
          local ratio = themes.contrast(colour, base[bg])
          assert(ratio >= 4.5, ("%s --%s %s on %s %s: %.2f:1"):format(id, item.id, colour, bg, base[bg], ratio))
        end
      end
    end
    if themes.contrast(base.paper, base.row) >= 4.5 and themes.contrast(base.paper, base.well) >= 4.5 then
      assert(out.paper == base.paper, id .. ": a readable theme colour is kept as it is")
    end
  end
  print("PASS: every theme's text colours reach 4.5:1 on rows and wells")
end
