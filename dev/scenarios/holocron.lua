-- ONB-03: the Holocron browses help topics by category and sends `help <word>`.
return { name = "holocron: categories, topics and help in game", run = function(t)
  t.post("lotj-holocron", "ready")
  local categories = t.last("lotj-holocron", "categories").list
  t.eq(categories[1].title, "PILOT", "categories start at the helm")
  t.post("lotj-holocron", "category", { index = 2 })
  local topics = t.last("lotj-holocron", "category").topics
  t.eq(t.last("lotj-holocron", "category").index, 2, "NAVIGATION opens")
  t.post("lotj-holocron", "topic", { index = topics[1].index })
  t.eq(t.last("lotj-holocron", "topic").detail.topic, topics[1].topic, "the first topic opens")
  t.post("lotj-holocron", "help")
  t.eq(t.lastSend():sub(1, 5), "help ", "IN-GAME HELP sends the game's help")
  t.post("lotj-holocron", "category", { index = 1 })
end }
