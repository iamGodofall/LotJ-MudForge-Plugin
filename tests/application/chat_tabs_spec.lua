-- UI-12 chat tabs use case (src/application/chat-tabs.lua): add, rename,
-- pick channels, remove and reset, stored per world (lotj-chat-tabs).
local rules = dofile("src/domain/chat-tabs.lua")
local app = dofile("src/application/chat-tabs.lua")

local stored, ok, heard = nil, true, 0
local tabs = app.new({ rules = rules, load = function() return stored end,
  save = function(values) stored = values; return ok end })
tabs.onChange(function() heard = heard + 1 end)

do
  assert(#tabs.list() == 5 and heard == 0)
  local id = tabs.add("  RP  ")
  assert(id == "t1" and heard == 1 and stored.tabs[6].id == "t1")
  local tab = rules.find(tabs.list(), "t1")
  assert(tab.name == "RP" and table.concat(tab.channels, ",") == "local", "a new tab starts on SAY")
  assert(tabs.toggle("t1", "tell") == true and table.concat(tab.channels, ",") == "local,tell")
  assert(tabs.toggle("t1", "local") == true and table.concat(tab.channels, ",") == "tell")
  assert(select(2, tabs.toggle("t1", "tell")) == "last", "a tab keeps one channel")
  assert(select(2, tabs.toggle("t1", "imm")) == "unknown" and select(2, tabs.toggle("x", "tell")) == "unknown")
  assert(tabs.rename("t1", "roleplay") == true and tab.name == "roleplay")
  assert(tabs.rename("local", "  ") == true and rules.find(tabs.list(), "local").name == nil, "blank: the default label")
  assert(select(2, tabs.rename("x", "a")) == "unknown")
  print("PASS: add a tab, pick its channels, rename it")
end

do
  assert(tabs.remove("t1") == true and rules.find(tabs.list(), "t1") == nil)
  assert(select(2, tabs.remove("t1")) == "unknown")
  for _ = 1, rules.MAX_TABS do tabs.add() end
  assert(#tabs.list() == rules.MAX_TABS and select(2, tabs.add("x")) == "full")
  assert(rules.find(tabs.list(), "t1").name == nil, "no name: the plain id label")
  ok = false
  local count, reason = tabs.reset()
  assert(count == 3 and reason == "unsaved" and #tabs.list() == 5)
  ok = true
  assert(tabs.reset() == 0, "nothing to reset")
  local again = app.new({ rules = rules, load = function() return stored end, save = function() return true end })
  assert(#again.list() == 5, "what was stored comes back")
  print("PASS: remove, the tab limit, reset and storage")
end
