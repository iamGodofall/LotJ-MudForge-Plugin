-- I18N-01 through the fake host: the pages carry the strings, lotj-lang saves
-- the language and relabels every kit window, and auto follows the locale a
-- page reports.
local fake_host = dofile("tests/support/fake_host.lua")

local function lastI18n(host, name) return host.last(name, "i18n") end

do -- nothing saved, an English client: en pages; lotj-lang pt relabels them
  local host = fake_host.new()
  host.loadPlugin()
  local page = host.widgets["lotj-datapad"].properties.content
  assert(page:find('<html lang="en">', 1, true), "en until told otherwise")
  assert(page:find('var LotjStrings={', 1, true) and page:find('"kit.close":"Close"', 1, true), "the page carries the strings")
  assert(page:find('data-t-aria="kit.close"', 1, true) and not page:find('aria-label="Close"', 1, true))
  host.post("lotj-datapad", "locale", { lang = "en-US" })
  assert(lastI18n(host, "lotj-datapad") == nil, "an English client changes nothing")

  host.commands["lotj-lang"]("pt")
  assert(host.tables["lotj-language"].choice == "pt-BR", "the choice is saved")
  for _, name in ipairs({ "lotj-datapad", "lotj-holocron", "lotj-station-console", "lotj-room-panel", "lotj-tutorial" }) do
    local message = assert(lastI18n(host, name), name .. " is relabelled")
    assert(message.lang == "pt-BR" and message.strings["kit.close"] == "Fechar")
  end
  local printed
  for _, call in ipairs(host.calls) do if call[1] == "print" then printed = call[2] end end
  assert(printed == "LOTJ idioma: pt-BR", "the answer is in the new language")
  for _, name in ipairs({ "lotj-status-bar", "lotj-event-feed", "lotj-opponent", "lotj-deck", "lotj-part-top", "lotj-part-log" }) do
    assert(host.widgets[name].properties.content:find("var LotjStrings=", 1, true), name .. " carries the strings")
    assert(lastI18n(host, name) and lastI18n(host, name).lang == "pt-BR", name .. " follows the language")
  end
  print("PASS: lotj-lang saves the language and relabels the kit windows")

  local fresh = fake_host.new({ tables = host.tables })
  fresh.loadPlugin()
  page = fresh.widgets["lotj-holocron"].properties.content
  assert(page:find('<html lang="pt-BR">', 1, true) and page:find('"kit.close":"Fechar"', 1, true), "the next session starts in pt-BR")
  assert(fresh.widgets["lotj-room-panel"].config.title == "LOTJ Sala" and fresh.widgets["lotj-part-log"].config.title == "LOTJ Registro RP",
    "window titles in the saved language")
  print("PASS: the next session builds the pages in the saved language")
end

do -- auto and a Portuguese client: the first report switches every window
  local host = fake_host.new()
  host.loadPlugin()
  host.post("lotj-tutorial", "locale", { lang = "pt-BR" })
  assert(lastI18n(host, "lotj-datapad").lang == "pt-BR", "auto follows the client")
  assert(host.tables["lotj-language"].choice == "auto" and host.tables["lotj-language"].detected == "pt-BR")
  host.commands["lotj-lang"]("en")
  assert(lastI18n(host, "lotj-datapad").lang == "en" and lastI18n(host, "lotj-datapad").strings["kit.close"] == "Close")
  print("PASS: auto picks pt-BR for a Portuguese client")
end

do -- I18N-02: command descriptions and the plugin's own answers in the saved language
  local saved = fake_host.new()
  saved.loadPlugin()
  saved.commands["lotj-lang"]("pt")
  local host = fake_host.new({ tables = saved.tables })
  host.loadPlugin()
  assert(host.descriptions["lotj-set"]:find("^Mostra ou muda"), host.descriptions["lotj-set"])
  assert(host.descriptions["lotj-layout"]:find("^Layout do deck"), host.descriptions["lotj-layout"])
  assert(host.descriptions["lotj-bot"]:find("^Bot %(só"), host.descriptions["lotj-bot"])
  local function printed()
    local last
    for _, call in ipairs(host.calls) do if call[1] == "print" then last = call[2] end end
    return last
  end
  host.commands["lotj-layout"]("unlock")
  assert(printed():find("^LOTJ layout · destravado"), printed())
  host.commands["lotj-theme"]("widget")
  assert(printed() == "LOTJ tema · uso: lotj-theme widget <id do widget>", printed())
  host.commands["lotj-refresh"]()
  assert(printed():find("^LOTJ · lendo score"), printed())
  print("PASS: command descriptions and answers follow the saved language")
end

do -- I18N-02: a new language sends the deck theme again, its name and menu in that language
  local host = fake_host.new()
  host.loadPlugin()
  host.post("lotj-deck", "ready", {})
  host.commands["lotj-lang"]("pt")
  local message = assert(host.last("lotj-deck", "deckTheme"), "the theme is sent again")
  assert(message.label == "NEUTRO" and message.list[1].label == "NEUTRO" and message.list[2].lore:find("^República"), message.label)
  print("PASS: lotj-lang relabels the deck theme and its menu")
end

do -- I18N-03: with pt-BR, a Portuguese command word is sent as the LotJ command; in en nothing changes
  local host = fake_host.new()
  host.loadPlugin()
  assert(host.env.onCommand(host.session.id, "olhar") == nil, "en: the line goes on as typed")
  host.commands["lotj-lang"]("pt")
  local before = #host.sends
  assert(host.env.onCommand(host.session.id, "olhar Ana") == false, "the typed line is replaced")
  assert(host.sends[before + 1] == "look Ana", tostring(host.sends[before + 1]))
  assert(host.env.onCommand(host.session.id, "look") == nil, "an English command goes on as typed")
  print("PASS: Portuguese command words go to the game in English")
end
