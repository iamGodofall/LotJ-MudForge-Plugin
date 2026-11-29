-- Pure domain spec for the Holocron (src/domain/holocron.lua, ONB-03).
local holocron = dofile("src/domain/holocron.lua")

local catalog = {
  base = "https://example.test/help?topic=",
  categories = {
    { id = "pilot", title = "PILOTO", group = "NAVE", count = 2 },
    { id = "guide-general", title = "GERAL", group = "GUIAS", count = 1 },
  },
  topics = {
    { c = 1, t = "AUTOPILOT", h = "autopilot", q = "AUTOPILOT", s = { 2, 3 } },
    { c = 1, t = "COURSE VECTOR", h = "course", q = "COURSE%20VECTOR", s = {} },
    { c = 2, t = "NEWBIE", h = "newbie;quit\n", q = "NEWBIE", s = { 9 } },
  },
}

do -- categories keep catalog order and counts
  local list = holocron.categories(catalog)
  assert(#list == 2 and list[1].index == 1 and list[1].title == "PILOTO" and list[1].group == "NAVE")
  assert(list[2].count == 1 and list[2].id == "guide-general")
  assert(#holocron.categories({}) == 0, "an empty catalog has no categories")
  print("PASS: categories in catalog order")
end

do -- topics of one category
  local list = holocron.topics(catalog, 1)
  assert(#list == 2 and list[1].index == 1 and list[1].topic == "AUTOPILOT" and list[2].index == 2)
  assert(#holocron.topics(catalog, 2) == 1)
  assert(#holocron.topics(catalog, 9) == 0 and #holocron.topics(catalog, "x") == 0, "unknown category")
  print("PASS: topics by category")
end

do -- detail: official page and resolved see-also
  local detail = holocron.detail(catalog, 1)
  assert(detail.topic == "AUTOPILOT" and detail.category == 1 and detail.categoryTitle == "PILOTO")
  assert(detail.url == "https://example.test/help?topic=AUTOPILOT")
  assert(#detail.seeAlso == 2 and detail.seeAlso[1].index == 2 and detail.seeAlso[2].topic == "NEWBIE")
  assert(#holocron.detail(catalog, 3).seeAlso == 0, "a see-also outside the catalog is dropped")
  assert(holocron.detail(catalog, 0) == nil and holocron.detail(catalog, "1") ~= nil and holocron.detail(catalog, nil) == nil)
  print("PASS: detail with the official page and see-also links")
end

do -- help command is one safe game command
  assert(holocron.helpCommand(catalog, 2) == "help course")
  assert(holocron.helpCommand(catalog, 3) == "help newbie,quit", "no stacked commands, no control characters")
  assert(holocron.helpCommand(catalog, 7) == nil)
  local blank = { categories = {}, topics = { { c = 1, t = "X", h = " ", q = "X", s = {} } } }
  assert(holocron.helpCommand(blank, 1) == nil, "a blank help word sends nothing")
  print("PASS: help <word> is one command")
end

do -- the generated catalog
  local real = dofile("src/domain/holocron-catalog.lua")
  local total = 0
  for _, category in ipairs(holocron.categories(real)) do
    assert(#holocron.topics(real, category.index) == category.count, category.id .. " count")
    total = total + category.count
  end
  assert(total == #real.topics and total == 1000, "every help topic is in one category")
  for index = 1, #real.topics do
    local detail = holocron.detail(real, index)
    assert(detail.url:find("^https://www%.legendsofthejedi%.com/help%?topic=."), "official page " .. detail.topic)
    assert(not detail.url:find("[%s\"<>]"), "the page URL is encoded: " .. detail.url)
  end
  print("PASS: the generated catalog covers all 1000 topics with official pages")
end
