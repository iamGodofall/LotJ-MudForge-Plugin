-- ONB-03 acceptance: the Holocron browses every help topic by category and
-- links to the official help. Only metadata is in the plugin.
-- Still to check in MudForge: the window, and that the terminal link opens the
-- official page in the browser.
local fake_host = dofile("tests/support/fake_host.lua")
local W = "lotj-holocron"

local host = fake_host.new()
host.loadPlugin()
local window = assert(host.widgets[W], "the Holocron window exists")
assert(window.visible == false and host.commands["lotj-holocron"], "opens hidden, with a command")

-- Navigation by category.
host.post(W, "ready", {})
local categories = host.last(W, "categories").list
assert(#categories == 31 and categories[1].group == "NAVE" and categories[#categories].group == "GUIAS")
local total = 0
for _, category in ipairs(categories) do
  host.post(W, "category", { index = category.index })
  local shown = host.last(W, "category")
  assert(shown.index == category.index and #shown.topics == category.count, category.title .. " lists its topics")
  total = total + #shown.topics
end
assert(total == 1000, "every help topic is reachable from a category")

-- A topic, its see-also and the official page.
host.commands["lotj-holocron"]("datamem")
assert(window.visible == true, "the command opens the window")
local detail = host.last(W, "topic").detail
assert(detail.topic == "DATAMEM" and detail.categoryTitle == "DATAPAD")
assert(detail.url == "https://www.legendsofthejedi.com/help?topic=DATAMEM")
assert(#detail.seeAlso > 0, "DATAMEM links to its see-also topics")
host.post(W, "page", {})
local link = host.links[#host.links]
assert(link.action == detail.url and link.text:find("DATAMEM", 1, true), "PÁGINA OFICIAL prints a link to the official page")
host.post(W, "help", {})
assert(host.sends[#host.sends] == "help datamem", "HELP NO JOGO sends the game's help")
host.post(W, "topic", { index = detail.seeAlso[1].index })
assert(host.last(W, "topic").detail.topic == detail.seeAlso[1].topic, "a see-also opens its topic")

-- No help text in the plugin: the catalog only has topic, word, page and links.
local catalog = host.env.loadModule("src/domain/holocron-catalog.lua")
for _, topic in ipairs(catalog.topics) do
  for key in pairs(topic) do
    assert(key == "c" or key == "t" or key == "h" or key == "q" or key == "s", "unexpected catalog field " .. key)
  end
end
print("PASS: ONB-03 browse by category, see-also, help in game and official page link")
