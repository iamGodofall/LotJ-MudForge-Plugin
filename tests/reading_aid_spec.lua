-- UI-13 reading aid (dyslexia, ADHD): a legible font, wider letter, word and
-- line spacing (WCAG 2.2 1.4.12, BDA style guide), no italics, no CSS capitals,
-- no motion or flicker, no decoration, a clear focus ring; the deck's text
-- colours softer, still 4.5:1. Works with clean mode.
local load_env = dofile("tests/support/load_env.lua")
local sent = {}
local env = setmetatable({ sendWidgetMessage = function(id, m) sent[#sent + 1] = { id, m } end }, { __index = _G })
local kit = load_env("src/adapters/ui/lotj-ui-kit.lua", env)()
kit.follow("lotj-deck")
kit.look({ read = true })
assert(sent[#sent][2].event == "look" and sent[#sent][2].read == true and sent[#sent][2].clean == false)
local page = kit.page({ body = "" })
assert(page:find("<html lang=\"en\" data-read>", 1, true), "a page built now starts with the aid")
kit.look({ read = true, clean = true })
assert(kit.page({ body = "" }):find("<html lang=\"en\" data-clean data-read>", 1, true), "both at once")
kit.look({})
local css = kit.page({ body = "" })
for _, rule in ipairs({
  'font-family:"Atkinson Hyperlegible"', "letter-spacing:.06em", "word-spacing:.16em", "line-height:1.5",
  "font-style:normal!important", "text-transform:none!important", "animation:none!important",
  "transition:none!important", "html[data-read] .crt::after", "html[data-read] :focus-visible{outline-width:3px" }) do
  assert(css:find(rule, 1, true), "kit reading rule: " .. rule)
end
local deck = io.open("src/adapters/ui/lotj-deck.lua"):read("*a")
assert(deck:find("html[data-read] .holo::after", 1, true), "the deck drops its decoration with the aid too")
print("PASS: the reading aid's look in the kit and the deck")

-- Softer text: paper and cream move toward the row, keep their hue family and 4.5:1, in every theme.
local themes = dofile("src/domain/deck-themes.lua")
local colors = dofile("src/domain/ui-colors.lua").new(themes)
for _, id in ipairs(themes.ORDER) do
  local vars = themes.get(id).vars
  local soft = colors.vars(vars, colors.merge(nil), { soft = true })
  for _, field in ipairs({ "paper", "cream" }) do
    assert(soft[field] ~= vars[field], id .. " " .. field .. " softened")
    assert(themes.contrast(soft[field], vars.row) < themes.contrast(vars[field], vars.row), id .. " " .. field .. " less glare")
    assert(themes.contrast(soft[field], vars.row) >= 4.5 and themes.contrast(soft[field], vars.well) >= 4.5, id .. " " .. field .. " readable")
  end
end
local picked = colors.vars(themes.get("neutral").vars, colors.merge({ text = { paper = "#FFFFFF" } }), { soft = true })
assert(picked.paper == "#FFFFFF", "a colour the player picked is kept")
print("PASS: softer text colours stay at 4.5:1 in every theme")

do -- through the fake host: stored per world; the deck gets the look and softer vars live
  local fake_host = dofile("tests/support/fake_host.lua")
  local host = fake_host.new()
  host.loadPlugin()
  local before = host.last("lotj-deck", "deckTheme")
  host.commands["lotj-set"]("reading_aid on")
  assert(host.tables["lotj-settings"].reading_aid == true)
  assert(host.last("lotj-deck", "look").read == true)
  local after = host.last("lotj-deck", "deckTheme")
  assert(after and (not before or after.vars.paper ~= before.vars.paper), "the deck repaints with softer text")
  host.commands["lotj-set"]("clean_mode on")
  local look = host.last("lotj-deck", "look")
  assert(look.read == true and look.clean == true, "clean mode keeps the aid")
  print("PASS: READING AID is stored and reaches the deck live")
end
