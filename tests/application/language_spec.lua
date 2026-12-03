-- Language use case (src/application/language.lua, I18N-01): the choice
-- (auto, en, pt-BR) is saved; auto follows the client locale a page reports;
-- listeners hear the resolved language when it changes; lotj-lang.
local I18n = dofile("src/domain/i18n.lua")
local Language = dofile("src/application/language.lua")
local i18n = I18n.new({ locales = { en = dofile("src/domain/locale-en.lua"), ["pt-BR"] = dofile("src/domain/locale-pt-BR.lua") },
  interpolate = dofile("src/domain/i18n-interpolate.lua") })

local saved = {}
local function make(state, save)
  saved[#saved + 1] = state
  return Language.new({ detect = I18n.detect, known = i18n.known, t = i18n.t,
    load = function() return saved[#saved] end,
    save = save or function(value) saved[#saved + 1] = value; return true end })
end

local language = make(nil)
assert(language.choice() == "auto" and language.resolved() == "en", "nothing saved: auto, en until a page reports")
local heard = {}
language.onChange(function(lang) heard[#heard + 1] = lang end)
language.clientLocale("pt-BR")
assert(language.resolved() == "pt-BR" and heard[1] == "pt-BR", "auto follows a Portuguese client")
assert(saved[#saved].detected == "pt-BR" and saved[#saved].choice == "auto", "the detected locale is kept for next time")
language.clientLocale("pt-PT")
assert(#heard == 1, "the same resolution is not announced again")
assert(make(saved[#saved]).resolved() == "pt-BR", "the next session starts in the detected language")
print("PASS: auto follows the client locale")

local ok = language.set("en")
assert(ok and language.resolved() == "en" and heard[2] == "en" and saved[#saved].choice == "en")
language.clientLocale("pt-BR")
assert(language.resolved() == "en" and #heard == 2, "an explicit choice wins over the client")
assert(language.set("auto") and language.resolved() == "pt-BR" and heard[3] == "pt-BR")
local bad, reason = language.set("klingon")
assert(bad == false and reason == "unknown")
assert(make({ choice = "xx", detected = 5 }).choice() == "auto", "an old or broken save falls back to auto")
print("PASS: an explicit choice is saved and wins")

local current = make({ choice = "auto", detected = "en" })
-- The root's wiring: the strings follow the resolved language.
current.onChange(function(lang) i18n.setLocale(lang) end)
i18n.setLocale(current.resolved())
assert(current.command("")[1] == "language: auto → en (lotj-lang auto | en | pt)")
assert(current.command("pt")[1] == "idioma: pt-BR", "the answer is in the new language")
assert(current.command("PORTUGUES")[1] == "idioma: pt-BR" and current.command({ "english" })[1] == "language: en")
assert(current.command("pt-br")[1] == "idioma: pt-BR" and current.command("en-US")[1]:find("^language: en"))
assert(current.command("auto")[1] == "language: auto → en")
assert(current.command("xx")[1] == "unknown language: xx (lotj-lang auto | en | pt)")
assert(current.command(nil)[1]:find("^language: auto"))
print("PASS: lotj-lang shows and sets the language")

do -- storage refused: it holds for this session and says so
  local failing = make({ choice = "en" }, function() return false end)
  failing.onChange(function(lang) i18n.setLocale(lang) end)
  assert(failing.command("pt")[1] == "idioma: pt-BR · não salvo: vale até o MudForge fechar")
  assert(failing.resolved() == "pt-BR")
  print("PASS: a refused save is reported")
end
