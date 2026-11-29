-- Holocron use case (ONB-03): keeps the open category and topic and sends the
-- game's own help or prints a link to the official page.
-- Ports:
--   catalog = src/domain/holocron-catalog.lua
--   rules   = src/domain/holocron.lua
--   send(command) -> true when the game received it, false when offline
--   link(label, url) -> prints a clickable link that opens the official page
--   publish(message) -> tells the view what happened ({ event = ... })

local function new(ports)
  local catalog, rules, send, link, publish = ports.catalog, ports.rules, ports.send, ports.link, ports.publish
  local category, topic = 1, nil

  local function showCategory()
    publish({ event = "category", index = category, topics = rules.topics(catalog, category) })
  end

  local function showTopic()
    publish({ event = "topic", detail = topic and rules.detail(catalog, topic) or false })
  end

  local function ready()
    publish({ event = "categories", list = rules.categories(catalog), current = category })
    showCategory()
    showTopic()
  end

  local function openCategory(index)
    index = tonumber(index)
    if not (index and catalog.categories[index]) then return false end
    category, topic = index, nil
    showCategory()
    showTopic()
    return true
  end

  local function openTopic(index)
    local detail = rules.detail(catalog, index)
    if not detail then return false end
    if detail.category ~= category then
      category = detail.category
      showCategory()
    end
    topic = detail.index
    showTopic()
    return true
  end

  local function help()
    local command = topic and rules.helpCommand(catalog, topic)
    if not command then return false end
    if not send(command) then
      publish({ event = "offline", command = command })
      return false
    end
    publish({ event = "sent", command = command })
    return true
  end

  local function official()
    local detail = topic and rules.detail(catalog, topic)
    if not detail then return false end
    link(detail.topic, detail.url)
    publish({ event = "linked", topic = detail.topic, url = detail.url })
    return true
  end

  -- `lotj-holocron <word>` opens the first topic whose name starts with the
  -- word, else the first topic that has it as a whole word ("NEW NEWBIE").
  local function find(word)
    word = type(word) == "string" and word:gsub("^%s+", ""):gsub("%s+$", ""):upper() or ""
    if word == "" then return false end
    for index, entry in ipairs(catalog.topics) do
      if entry.t:upper():sub(1, #word) == word then return openTopic(index) end
    end
    for index, entry in ipairs(catalog.topics) do
      if (" " .. entry.t:upper() .. " "):find(" " .. word .. " ", 1, true) then return openTopic(index) end
    end
    return false
  end

  return {
    ready = ready, openCategory = openCategory, openTopic = openTopic, help = help, official = official, find = find,
    current = function() return category, topic end,
  }
end

return { new = new }
