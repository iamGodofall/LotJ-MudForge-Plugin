-- Locale tables (src/domain/locale-*.lua, I18N-01): every en key exists in
-- pt-BR, each translation uses the same %{placeholders}, plural entries keep
-- one/other, and only %{name} placeholders are used (the page script reads
-- those too; kikito's %<x>.d and %s forms are Lua-only).
local I18n = dofile("src/domain/i18n.lua")
local EN = dofile("src/domain/locale-en.lua")
local PT = dofile("src/domain/locale-pt-BR.lua")

local missing = I18n.missing(EN, PT)
assert(#missing == 0, "pt-BR lacks: " .. table.concat(missing, ", "))
-- Text a domain catalog keeps in English (the tutorial steps...) has its
-- pt-BR under the catalog's prefix (tests/domain/locale_catalogs_spec.lua).
local CATALOGS = { "^tutorial%.[%w_]+%.title$", "^tutorial%.[%w_]+%.body$", "^tutorial%.[%w_]+%.%d+$",
  -- The deck view (src/domain/deck.lua): its catalogs keep the English.
  "^deck%.act%.", "^deck%.posture%.", "^deck%.station%.", "^deck%.filter%.", "^deck%.tag%.", "^deck%.mode%.",
  "^deck%.dir%.", "^deck%.pane%.", "^deck%.sys%.", "^deck%.top%.", "^deck%.dock%.", "^deck%.shortcut%.",
  -- The holomap legend (src/domain/holomap.lua).
  "^map%.legend%.",
  -- The CHARACTER and AUTO panels and the switches (src/application/character.lua,
  -- automation.lua, src/domain/settings.lua).
  "^char%.tab%.", "^auto%.", "^setting%.",
  -- The deck themes (src/domain/deck-themes.lua).
  "^theme%.",
  -- The station consoles (src/domain/console-catalog.lua, flight-gates.lua).
  "^console%.group%.", "^console%.gate%.", "^console%.station%.",
  -- The bot and the automations (src/application/bot.lua, autorepair.lua, autoflight.lua, autocargo.lua).
  "^bot%.", "^repair%.", "^fly%.", "^cargo%.",
  -- The other terminal answers (settings, event feed, comlinks, gmap, combatstats, session log, tools).
  "^set%.", "^feed%.terminal%.", "^comlinks%.", "^gmap%.", "^combat%.", "^log%.", "^tools%.", "^deck%.value%." }
local extra = {}
for _, key in ipairs(I18n.missing(PT, EN)) do
  local catalog = false
  for _, pattern in ipairs(CATALOGS) do catalog = catalog or key:find(pattern) ~= nil end
  if not catalog then extra[#extra + 1] = key end
end
assert(#extra == 0, "pt-BR has keys en does not: " .. table.concat(extra, ", "))

local function values(entry)
  if type(entry) == "table" then
    assert(type(entry.one) == "string" and type(entry.other) == "string", "a plural entry has one and other")
    return { entry.one, entry.other }
  end
  assert(type(entry) == "string" and entry ~= "", "an entry is text or a plural table")
  return { entry }
end
local function same(a, b)
  for name in pairs(a) do if not b[name] then return false end end
  for name in pairs(b) do if not a[name] then return false end end
  return true
end

local en, pt = I18n.placeholders(EN), I18n.placeholders(PT)
for key, entry in pairs(PT) do
  if EN[key] == nil then
    for _, text in ipairs(values(entry)) do
      assert(not text:gsub("%%{%s*[%w_]+%s*}", ""):find("%%[%a<]"), key .. ": only %{name} placeholders")
    end
  end
end
for key, entry in pairs(EN) do
  assert(key:match("^[a-z][a-z0-9_]*%.[%w_.%-]+$"), "keys are area.name: " .. key)
  assert(same(en[key], pt[key]), key .. ": pt-BR uses other placeholders")
  for _, list in ipairs({ values(entry), values(PT[key]) }) do
    for _, text in ipairs(list) do
      local bare = text:gsub("%%{%s*[%w_]+%s*}", "")
      assert(not bare:find("%%[%a<]"), key .. ": only %{name} placeholders: " .. text)
    end
  end
end
print("PASS: every en key is in pt-BR with the same placeholders")

do -- live check 2026-12-03: hail on the ground calls a car, from a ship it contacts; never "saudar"
  assert(PT["deck.act.hail"] == "CARRO" and PT["room.taxi"] == "CARRO" and PT["deck.hail"] == "CARRO · DESTINOS")
  assert(PT["deck.hail.close.tip"] == "Fechar a janela do CARRO")
  assert(PT["deck.contactmenu.hail"] == "CONTATAR ▸")
  for key, entry in pairs(PT) do
    for _, text in ipairs(values(entry)) do assert(not text:lower():find("saud"), key .. ": no \"saudar\" for hail") end
  end
  print("PASS: hail reads CARRO on the ground and CONTATAR from a ship")
end
