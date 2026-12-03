-- i18n rules (src/domain/i18n.lua, I18N-01): t(key, vars) with %{name}
-- interpolation (kikito's i18n.lua interpolate, vendored), one/other plurals,
-- the en fallback, the flat string table pages get, and client-locale detection.
local I18n = dofile("src/domain/i18n.lua")
local interpolate = dofile("src/domain/i18n-interpolate.lua")

local EN = {
  ["hello"] = "Hello, %{name}",
  ["credits"] = { one = "%{count} credit", other = "%{count} credits" },
  ["only.en"] = "English only",
  ["pct"] = "100% charged",
}
local PT = {
  ["hello"] = "Olá, %{name}",
  ["credits"] = { one = "%{count} crédito", other = "%{count} créditos" },
  ["pct"] = "100% carregado",
}
local i18n = I18n.new({ locales = { en = EN, ["pt-BR"] = PT }, interpolate = interpolate })

assert(i18n.locale() == "en", "en until told otherwise")
assert(i18n.t("hello", { name = "Kel" }) == "Hello, Kel")
assert(i18n.t("credits", { count = 1 }) == "1 credit" and i18n.t("credits", { count = 0 }) == "0 credits")
assert(i18n.t("credits", { count = 2 }) == "2 credits" and i18n.t("credits", { count = -1 }) == "-1 credit")
assert(i18n.t("credits") == "nil credits", "no count: other, and kikito prints a missing value as nil")
assert(i18n.t("pct") == "100% charged", "a bare % stays")
assert(i18n.t("nope.key") == "nope.key", "an unknown key shows itself")
print("PASS: en interpolation and plurals")

assert(i18n.setLocale("pt-BR") == true and i18n.locale() == "pt-BR")
assert(i18n.t("hello", { name = "Kel" }) == "Olá, Kel")
assert(i18n.t("credits", { count = 0 }) == "0 crédito", "pt-BR (CLDR): 0 and 1 are one")
assert(i18n.t("credits", { count = 1 }) == "1 crédito" and i18n.t("credits", { count = 1.5 }) == "1.5 créditos")
assert(i18n.t("credits", { count = 3 }) == "3 créditos")
assert(i18n.t("only.en") == "English only", "a key pt-BR lacks falls back to en")
assert(i18n.setLocale("xx") == false and i18n.locale() == "pt-BR", "an unknown locale changes nothing")
assert(i18n.known("en") and i18n.known("pt-BR") and not i18n.known("pt"))
print("PASS: pt-BR, its plural rule and the en fallback")

local strings = i18n.strings()
assert(strings["hello"] == "Olá, %{name}" and strings["only.en"] == "English only", "pages get pt-BR over en")
assert(strings["credits"].one == "%{count} crédito")
strings["hello"] = "changed"
assert(i18n.t("hello", { name = "x" }) == "Olá, x", "the copy is the caller's")
print("PASS: the flat string table for pages")

assert(I18n.detect("pt-BR") == "pt-BR" and I18n.detect("pt") == "pt-BR" and I18n.detect("PT_pt") == "pt-BR")
assert(I18n.detect("en-US") == "en" and I18n.detect("de") == "en" and I18n.detect(nil) == "en" and I18n.detect({}) == "en")
assert(I18n.plural("en", 0) == "other" and I18n.plural("pt-BR", 0) == "one" and I18n.plural("pt-BR", 2) == "other")
print("PASS: client locale detection")

local missing = I18n.missing(EN, PT)
assert(#missing == 1 and missing[1] == "only.en")
assert(#I18n.missing(PT, EN) == 0)
local wrong = I18n.placeholders({ a = "%{x} and %{y}", b = { one = "%{count}", other = "%{count} %{z}" } })
assert(wrong.a.x and wrong.a.y and wrong.b.count and wrong.b.z)
print("PASS: missing keys and placeholders, for the locale specs")

do -- kikito's interpolate, vendored verbatim: the forms it supports
  assert(interpolate("%{a}-%{ b }", { a = 1, b = "two" }) == "1-two")
  assert(interpolate("%%{a}", { a = 1 }) == "%{a}", "%%{ escapes a placeholder")
  assert(interpolate("%<n>.d left", { n = 3 }) == "3 left" and interpolate("%%<n>.d", { n = 3 }) == "%<n>.d")
  assert(interpolate("%s and %s", { "x", "y" }) == "x and y")
  assert(interpolate("50%") == "50%" and interpolate("5%%s", {}) == "5%s")
  local P2, P4 = string.rep("%", 2), string.rep("%", 4)
  assert(interpolate("a" .. P4 .. "b") == "a" .. P2 .. "b" and interpolate("a" .. P4 .. "d") == "a%d",
    "doubled percents come back from format")
  print("PASS: vendored interpolate")
end
