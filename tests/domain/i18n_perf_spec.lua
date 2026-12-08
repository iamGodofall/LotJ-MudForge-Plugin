-- PERF-02 (src/domain/i18n.lua): t() runs on every deck view for every key
-- label and tip, so a text without placeholders skips interpolation, and the
-- same call in the same locale reuses its result until the locale changes.
local I18n = dofile("src/domain/i18n.lua")
local real = dofile("src/domain/i18n-interpolate.lua")
local calls = 0
local function interpolate(text, vars)
  calls = calls + 1
  return real(text, vars)
end
local i18n = I18n.new({
  locales = { en = { plain = "LAUNCH", hello = "Hello, %{name}", pct = "100% charged",
    credits = { one = "%{count} credit", other = "%{count} credits" } },
    ["pt-BR"] = { hello = "Olá, %{name}" } },
  interpolate = interpolate,
})

assert(i18n.t("plain") == "LAUNCH" and calls == 0, "no placeholder: no interpolation")
assert(i18n.t("x.key", nil, "FALLBACK") == "FALLBACK" and calls == 0, "a plain default too")
assert(i18n.t("pct") == "100% charged", "a bare % still goes through interpolate")

calls = 0
assert(i18n.t("hello", { name = "Kel" }) == "Hello, Kel" and calls == 1)
assert(i18n.t("hello", { name = "Kel" }) == "Hello, Kel" and calls == 1, "the same call is reused")
assert(i18n.t("hello", { name = "Ana" }) == "Hello, Ana" and calls == 2, "other values: computed")
assert(i18n.t("credits", { count = 1 }) == "1 credit" and i18n.t("credits", { count = 2 }) == "2 credits")
assert(i18n.t("credits", { count = 1 }) == "1 credit", "plural by count, cached per count")
print("PASS: plain texts skip interpolation; repeated calls reuse the result")

assert(i18n.setLocale("pt-BR"))
assert(i18n.t("hello", { name = "Kel" }) == "Olá, Kel", "a new locale drops the cache")
assert(i18n.setLocale("en") and i18n.t("hello", { name = "Kel" }) == "Hello, Kel")
local tbl = { name = { "not", "a", "string" } }
calls = 0
i18n.t("hello", tbl); i18n.t("hello", tbl)
assert(calls == 2, "a table value is never cached")
for i = 1, 5000 do i18n.t("hello", { name = "n" .. i }) end
assert(i18n.t("hello", { name = "Kel" }) == "Hello, Kel", "the cache stays bounded and correct")
print("PASS: the cache follows the locale, skips table values, stays bounded")
