-- Holocron (ONB-03): browse the public help topics by category. Pure: reads a
-- catalog table (src/domain/holocron-catalog.lua) and returns plain tables.
-- The catalog holds metadata only; the help text stays in the game and on the
-- official site.

local function topicAt(catalog, index)
  index = tonumber(index)
  return index and catalog.topics and catalog.topics[index], index
end

local function categories(catalog)
  local list = {}
  for index, category in ipairs(catalog.categories or {}) do
    list[index] = { index = index, id = category.id, title = category.title, group = category.group, count = category.count }
  end
  return list
end

local function topics(catalog, category)
  category = tonumber(category)
  local list = {}
  for index, topic in ipairs(catalog.topics or {}) do
    if topic.c == category then list[#list + 1] = { index = index, topic = topic.t } end
  end
  return list
end

local function detail(catalog, index)
  local topic
  topic, index = topicAt(catalog, index)
  if not topic then return nil end
  local links = {}
  for _, target in ipairs(topic.s) do
    local other = catalog.topics[target]
    if other then links[#links + 1] = { index = target, topic = other.t } end
  end
  local category = catalog.categories[topic.c] or {}
  return {
    index = index, topic = topic.t, category = topic.c, categoryTitle = category.title,
    url = catalog.base .. topic.q, seeAlso = links,
  }
end

-- `help <word>` as one game command: ";" would stack commands in MudForge.
local function helpCommand(catalog, index)
  local topic = topicAt(catalog, index)
  if not topic then return nil end
  local word = topic.h:gsub("%c", " "):gsub(";", ","):gsub("^%s+", ""):gsub("%s+$", "")
  if word ~= "" then return "help " .. word end
end

return { categories = categories, topics = topics, detail = detail, helpCommand = helpCommand }
