-- UI-14 clean mode: kit.look() marks new pages and tells every open one; the
-- kit and deck CSS strip the decoration (wear, grain, scanlines, ornaments,
-- stripes, glows) and keep the theme's colours.
local load_env = dofile("tests/support/load_env.lua")
local sent = {}
local env = setmetatable({ sendWidgetMessage = function(id, message) sent[#sent + 1] = { id, message } end }, { __index = _G })
local kit = load_env("src/adapters/ui/lotj-ui-kit.lua", env)()

assert(not kit.page({ body = "" }):find("<html lang=\"en\" data-clean>", 1, true), "off by default")
local heard = {}
kit.follow("lotj-deck")
kit.follow(function(message) heard[#heard + 1] = message end)
kit.look({ clean = true })
assert(sent[#sent][1] == "lotj-deck" and sent[#sent][2].event == "look" and sent[#sent][2].clean == true)
assert(heard[1].event == "look" and heard[1].clean == true, "pads inside the deck hear it too")
assert(kit.page({ body = "" }):find("<html lang=\"en\" data-clean>", 1, true), "a page built now starts clean")
kit.look({ clean = false })
assert(not kit.page({ body = "" }):find("<html lang=\"en\" data-clean>", 1, true))
print("PASS: kit.look marks new pages and tells every open one")

local page = kit.page({ body = "" })
assert(page:find("html[data-clean] *{--wear-amount:0!important;--grain-amount:0!important", 1, true), "no wear, no grain")
assert(page:find("html[data-clean] .crt::after", 1, true), "no scanlines on the pads")
local deck = io.open("src/adapters/ui/lotj-deck.lua"):read("*a")
-- data-hw sits on <html> with data-clean, so the theme rules need the compound
-- html[data-clean][data-hw]; a descendant "html[data-clean] [data-hw]" never matches.
for _, rule in ipairs({ "html[data-clean] .holo::after", "html[data-clean][data-hw] .dk::before",
  "html[data-clean][data-hw] .sub::before", "html[data-clean][data-hw] .sub::after",
  "html[data-clean][data-hw] .top::before", "html[data-clean] .cp-sky::after",
  "html[data-clean][data-hw=\"beskar\"] .deck{background-image:none!important}",
  "html[data-clean][data-hw=\"beskar\"] .top{background-image:linear-gradient(",
  "html[data-clean] .dk{box-shadow:none!important}" }) do
  assert(deck:find(rule, 1, true), "deck clean rule: " .. rule)
end
assert(not deck:find("html%[data%-clean%] %[data%-hw") and not deck:find("html%[data%-read%] %[data%-hw"),
  "no descendant [data-hw] under html: it never matches")
assert(page:find("html[data-clean] .os-scrollbar-handle{background-image:none!important}", 1, true),
  "no stripes on the scrollbar handles")
print("PASS: the kit and deck CSS strip the decoration in clean mode")

do -- through the fake host: the switch is stored per world and reaches the deck and the pads live
  local fake_host = dofile("tests/support/fake_host.lua")
  local host = fake_host.new()
  host.loadPlugin()
  assert(not host.widgets["lotj-deck"].properties.content:find("<html lang=\"en\" data-clean>", 1, true))
  host.commands["lotj-set"]("clean_mode on")
  assert(host.tables["lotj-settings"].clean_mode == true)
  assert(host.last("lotj-deck", "look").clean == true, "the deck goes clean at once")
  host.commands["lotj-set"]("clean_mode off")
  assert(host.last("lotj-deck", "look").clean == false)
  local again = fake_host.new({ tables = { ["lotj-settings"] = { clean_mode = true } } })
  again.loadPlugin()
  assert(again.widgets["lotj-deck"].properties.content:find("<html lang=\"en\" data-clean>", 1, true), "a stored clean mode starts clean")
  print("PASS: CLEAN SCREEN is stored and reaches the deck live and on load")
end
