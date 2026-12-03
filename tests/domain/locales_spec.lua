-- Locale tables (src/domain/locale-*.lua, I18N-01): every en key exists in
-- pt-BR, each translation uses the same %{placeholders}, plural entries keep
-- one/other, and only %{name} placeholders are used (the page script reads
-- those too; kikito's %<x>.d and %s forms are Lua-only).
local I18n = dofile("src/domain/i18n.lua")
local EN = dofile("src/domain/locale-en.lua")
local PT = dofile("src/domain/locale-pt-BR.lua")

local missing = I18n.missing(EN, PT)
assert(#missing == 0, "pt-BR lacks: " .. table.concat(missing, ", "))
local extra = I18n.missing(PT, EN)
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
for key, entry in pairs(EN) do
  assert(key:match("^[a-z][a-z0-9_]*%.[a-z0-9_.%-]+$"), "keys are dotted lower case: " .. key)
  assert(same(en[key], pt[key]), key .. ": pt-BR uses other placeholders")
  for _, list in ipairs({ values(entry), values(PT[key]) }) do
    for _, text in ipairs(list) do
      local bare = text:gsub("%%{%s*[%w_]+%s*}", "")
      assert(not bare:find("%%[%a<]"), key .. ": only %{name} placeholders: " .. text)
    end
  end
end
print("PASS: every en key is in pt-BR with the same placeholders")
