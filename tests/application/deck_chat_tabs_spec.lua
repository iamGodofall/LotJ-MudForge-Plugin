-- UI-12 chat tabs in the deck (src/application/deck.lua): the RP LOG tabs
-- after ALL come from the player's list; one tab can show several channels,
-- and each tab that shows a channel counts its unread lines.
local rules = dofile("src/domain/deck.lua")
local tabRules = dofile("src/domain/chat-tabs.lua")
local tabApp = dofile("src/application/chat-tabs.lua")
local app = dofile("src/application/deck.lua")

local chatTabs = tabApp.new({ rules = tabRules, load = function() return nil end, save = function() return true end })
local published = {}
local deck = app.new({ rules = rules, chatTabs = chatTabs, chatTabRules = tabRules,
  publish = function(message) published[#published + 1] = message end, send = function() return true end })
chatTabs.onChange(function() deck.tabs() end)
local function view()
  for i = #published, 1, -1 do if published[i].event == "view" then return published[i].view end end
end
local function find(list, id)
  for _, item in ipairs(list) do if item.id == id then return item end end
end

do
  deck.ready()
  local filters = view().filters
  assert(#filters == 6 and filters[1].id == "all" and filters[1].channels == nil)
  assert(filters[2].id == "local" and filters[2].label == "SAY" and filters[2].color == "amber")
  assert(filters[2].channels[1] == "local" and filters[5].label == "CN0")
  print("PASS: the default tabs are the deck's own, each with its channel")
end

do
  local id = chatTabs.add("roleplay")
  chatTabs.toggle(id, "tell")
  chatTabs.remove("tell")
  local tab = find(view().filters, id)
  assert(tab.label == "roleplay" and table.concat(tab.channels, ",") == "local,tell" and tab.color == "amber")
  assert(tab.tip == "Show only roleplay lines in the RP LOG.")
  assert(find(view().filters, "tell") == nil, "a removed tab is gone at once")
  deck.selectChannel("clan")
  deck.chat({ channel = "tell", sender = "Rojan", text = "hi" }, 1)
  deck.chat({ channel = "local", sender = "Ana", text = "yo" }, 2)
  deck.chat({ channel = "ooc", sender = "Ana", text = "lol" }, 3)
  assert(find(view().filters, id).label == "roleplay·2", "one tab counts both its channels")
  assert(find(view().filters, "ooc").label == "OOC·1")
  deck.selectChannel(id)
  assert(view().channel == id and find(view().filters, id).active and find(view().filters, id).label == "roleplay")
  deck.chat({ channel = "local", sender = "Ana", text = "again" }, 4)
  assert(find(view().filters, id).label == "roleplay", "the open tab counts nothing")
  print("PASS: a player's tab shows several channels and counts them")
end

do
  deck.selectChannel("tell")
  assert(view().channel == "all", "a tab that is gone: ALL")
  local id = view().filters[#view().filters].id
  deck.selectChannel("clan")
  deck.chat({ channel = "local", sender = "Ana", text = "x" }, 5)
  deck.selectChannel(id)
  chatTabs.remove(id)
  assert(view().channel == "all", "removing the open tab goes back to ALL")
  deck.selectChannel("clan")
  deck.chat({ channel = "ooc", sender = "Ana", text = "x" }, 6)
  chatTabs.remove("ooc")
  assert(find(view().filters, "ooc") == nil and view().channel == "clan")
  deck.selectChannel(nil)
  assert(view().channel == "all")
  print("PASS: removing a tab drops its count and closes it")
end
