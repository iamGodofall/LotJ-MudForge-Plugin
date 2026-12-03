-- UI kit strings, Lua side (I18N-01): page() writes the locale table as a safe
-- JavaScript literal and the page language; relabel() reaches every kit
-- window and followed page; with no language port, pages are en and empty.
local load_env = dofile("tests/support/load_env.lua")
local posts = {}
local kit = load_env("src/adapters/ui/lotj-ui-kit.lua", setmetatable({
  sendWidgetMessage = function(id, message) posts[#posts + 1] = { id, message } end,
}, { __index = _G }))()

local bare = kit.page({ body = "" })
assert(bare:find('<html lang="en">', 1, true) and bare:find("var LotjStrings={},LotjLang=\"en\";", 1, true))
kit.relabel()
assert(#posts == 0, "no language port: nothing to relabel")
assert(kit.t("x.y", nil, "Default") == "Default" and kit.t("x.y") == "x.y", "no port: the default, or the key")
print("PASS: no language port, en and no strings")

local lang = "pt-BR"
local BACKSLASH = string.char(92)
local strings = { ["kit.close"] = "Fechar", ["x.quote"] = 'a "b" ' .. BACKSLASH .. ' c\n</script>\t\1',
  ["x.count"] = { one = "%{count} crédito", other = "%{count} créditos" } }
local detected = {}
kit.language({ lang = function() return lang end, strings = function() return strings end,
  t = function(key) return strings[key] end,
  detected = function(value) detected[#detected + 1] = value end })
local html = kit.page({ body = "" })
assert(html:find('<html lang="pt-BR">', 1, true))
assert(html:find('"kit.close":"Fechar"', 1, true))
assert(html:find('"x.count":{"one":"%{count} crédito","other":"%{count} créditos"}', 1, true))
-- Expected, with B for one backslash.
local expected = ('"x.quote":"a B"bB" BB cBnBu003c/script>BtBu0001"'):gsub("B", BACKSLASH)
assert(html:find(expected, 1, true), "quotes, backslashes, control characters and </script> are escaped")
assert(kit.jsString("ok") == '"ok"')
assert(kit.t("kit.close") == "Fechar", "widgets translate their Lua-side text through the kit")
print("PASS: the page carries the strings as a safe literal")

kit.follow("deck-id")
kit.relabel()
assert(#posts == 1 and posts[1][1] == "deck-id" and posts[1][2].event == "i18n" and posts[1][2].lang == "pt-BR"
  and posts[1][2].strings["kit.close"] == "Fechar", "a followed page is relabelled")
print("PASS: relabel reaches followed pages")
