-- Holocron use case spec (src/application/holocron.lua, ONB-03).
local application = dofile("src/application/holocron.lua")
local rules = dofile("src/domain/holocron.lua")

local catalog = {
  base = "https://example.test/help?topic=",
  categories = {
    { id = "pilot", title = "PILOTO", group = "NAVE", count = 3 },
    { id = "guide-general", title = "GERAL", group = "GUIAS", count = 1 },
  },
  topics = {
    { c = 1, t = "AUTOPILOT", h = "autopilot", q = "AUTOPILOT", s = { 3 } },
    { c = 1, t = "COURSE", h = "course", q = "COURSE", s = {} },
    { c = 2, t = "NEWBIE", h = "newbie", q = "NEWBIE", s = {} },
    { c = 1, t = "COURSE VECTOR", h = "course", q = "COURSE%20VECTOR", s = {} },
  },
}

local function setup(online)
  local sent, links, messages = {}, {}, {}
  local app = application.new({
    catalog = catalog, rules = rules,
    send = function(command) sent[#sent + 1] = command; return online ~= false end,
    link = function(label, url) links[#links + 1] = { label, url } end,
    publish = function(message) messages[#messages + 1] = message end,
  })
  local function last(event)
    for i = #messages, 1, -1 do
      if messages[i].event == event then return messages[i] end
    end
  end
  return app, sent, links, messages, last
end

do -- ready lists categories, the first category and no topic
  local app, _, _, _, last = setup()
  app.ready()
  assert(#last("categories").list == 2 and last("categories").current == 1)
  assert(#last("category").topics == 3 and last("topic").detail == false)
  print("PASS: ready shows the categories and the first category")
end

do -- browse a category, open a topic, follow a see-also into another category
  local app, sent, _, messages, last = setup()
  assert(app.openCategory(2) and last("category").index == 2 and #last("category").topics == 1)
  assert(not app.openCategory(5) and not app.openCategory("x"), "unknown category")
  assert(app.openTopic(1) and last("category").index == 1, "a topic opens its category")
  assert(last("topic").detail.topic == "AUTOPILOT")
  local count = #messages
  assert(app.openTopic(2) and #messages == count + 1, "same category: only the topic changes")
  assert(app.openTopic(3) and last("category").index == 2 and last("topic").detail.topic == "NEWBIE")
  assert(not app.openTopic(9))
  local category, topic = app.current()
  assert(category == 2 and topic == 3)
  assert(#sent == 0, "browsing sends nothing")
  print("PASS: categories, topics and see-also")
end

do -- help in game, offline, official page
  local app, sent, links, _, last = setup()
  assert(not app.help() and not app.official(), "nothing open, nothing sent")
  app.openTopic(2)
  assert(app.help() and sent[1] == "help course" and last("sent").command == "help course")
  assert(app.official() and links[1][1] == "COURSE" and links[1][2] == "https://example.test/help?topic=COURSE")
  assert(last("linked").url == links[1][2])
  local offline, offlineSent, _, _, offlineLast = setup(false)
  offline.openTopic(1)
  assert(not offline.help() and offlineSent[1] == "help autopilot" and offlineLast("offline"))
  print("PASS: help in game, offline and the official page link")
end

do -- find by name
  local app, _, _, _, last = setup()
  assert(app.find("  cou ") and last("topic").detail.topic == "COURSE")
  assert(app.find("vector") and last("topic").detail.topic == "COURSE VECTOR", "a whole word inside the name")
  assert(not app.find("zzz") and not app.find("") and not app.find(nil))
  print("PASS: find opens the first topic by name")
end
