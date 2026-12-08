-- Preview builder (Lua side). Prints JSON { page, fixtures } on stdout:
--   page      the deck widget's real HTML (kit page + own terminal + deck)
--   fixtures  per scenario, the messages the real deck use case publishes
--             (view, tags) plus the terminal lines, in order.
--   themes    per console (deck-themes.lua), the deck's own deckTheme message.
-- Run from the repository root: lua scripts/dev/preview/build.lua <fixture>...
-- scripts/dev/build_preview.py wraps it into a page you open in a browser.

local function encode(value)
  local kind = type(value)
  if kind == "nil" then return "null" end
  if kind == "boolean" or kind == "number" then return tostring(value) end
  if kind == "string" then
    return '"' .. value:gsub('[%c"\\]', function(c)
      local map = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
      return map[c] or string.format("\\u%04x", c:byte())
    end) .. '"'
  end
  local count = 0
  for _ in pairs(value) do count = count + 1 end
  if count == #value then
    local out = {}
    for i, item in ipairs(value) do out[i] = encode(item) end
    return "[" .. table.concat(out, ",") .. "]"
  end
  local keys = {}
  for key in pairs(value) do keys[#keys + 1] = tostring(key) end
  table.sort(keys)
  local out = {}
  for _, key in ipairs(keys) do out[#out + 1] = encode(key) .. ":" .. encode(value[key]) end
  return "{" .. table.concat(out, ",") .. "}"
end

-- The page: the real widgets with MudForge's widget calls recorded.
local content, sent
LotjHost = {
  createWidget = function(config) return config.name end,
  registerWidgetEvent = function() end,
  sendWidgetMessage = function(id, message) if id == "lotj-deck" then sent = message end end,
  setWidgetProperty = function(id, _, value) if id == "lotj-deck" then content = value end end,
  moveWidget = function() end, resizeWidget = function() end, setWidgetAppearance = function() end,
}
local kit = dofile("src/adapters/ui/lotj-ui-kit.lua")
-- I18N-01: English strings, as src/lotj.lua hands them to the kit; without them
-- the page shows the locale keys.
local i18n = dofile("src/domain/i18n.lua").new({
  locales = { en = dofile("src/domain/locale-en.lua"), ["pt-BR"] = dofile("src/domain/locale-pt-BR.lua") },
  interpolate = dofile("src/domain/i18n-interpolate.lua"),
})
i18n.setLocale("en")
kit.language({ lang = i18n.locale, strings = i18n.strings, t = i18n.t, detected = function() return "en" end })
local font = dofile("src/adapters/ui/lotj-ui-font.lua")
local terminal = dofile("src/adapters/ui/lotj-terminal.lua").create({ newApp = function() return {} end })
local deckThemes = dofile("src/domain/deck-themes.lua")
local deck = dofile("src/adapters/ui/lotj-deck.lua").create({
  themes = deckThemes,
  kit = kit, font = font, aurebesh = true, terminal = terminal, graphics = dofile("src/adapters/ui/lotj-graphics.lua"),
  cockpit = (function()  -- as src/lotj.lua wires it: the painted canopies (ART-01) join the cockpit CSS
    local ui, art, css = dofile("src/adapters/ui/lotj-cockpit.lua"), dofile("src/adapters/ui/lotj-canopy-art.lua"), {}
    for n = 1, art.parts do css[n] = dofile("src/adapters/ui/lotj-canopy-art-" .. n .. ".lua") end
    return { markup = ui.markup, css = ui.css .. table.concat(css), script = ui.script }
  end)(),
  size = function() return { width = 1440, height = 900 } end,
  narrow = dofile("src/domain/deck.lua").NARROW,
  newApp = function() return {} end,
})

-- The scenarios: each fixture drives the real deck use case.
local rules = dofile("src/domain/deck.lua")
local deckApp = dofile("src/application/deck.lua")
local cockpitRules = dofile("src/domain/cockpit.lua")
local fixtures = {}
for _, name in ipairs(arg) do
  local fixture = dofile("scripts/dev/preview/fixtures/" .. name .. ".lua")
  local messages = {}
  local app = deckApp.new({
    rules = rules, cockpit = cockpitRules,
    publish = function(message) messages[#messages + 1] = message end,
    send = function() return true end,
    open = function() return true end,
  })
  for _, call in ipairs(fixture.calls or {}) do app[call[1]](call[2], call[3]) end
  for _, line in ipairs(fixture.look or {}) do app.lookLine(line) end
  local lines = {}
  for i, line in ipairs(fixture.lines or {}) do
    lines[i] = { id = i, text = line.text, kind = line.kind }
    if line.chat then app.chat(line.chat, i) end
  end
  app.ready()
  local out = {}
  for _, message in ipairs(messages) do
    if message.event == "tag" then out[#out + 1] = message end
  end
  out[#out + 1] = { event = "term.reset", lines = lines, secret = false }
  out[#out + 1] = messages[#messages]
  fixtures[name] = { title = fixture.title, messages = out }
end

-- The consoles: the message the deck itself sends when a player picks one.
local themes = {}
for _, name in ipairs(deckThemes.ORDER) do
  deck.theme(name)
  themes[name] = sent
end

io.write(encode({ page = content, fixtures = fixtures, themes = themes }))
