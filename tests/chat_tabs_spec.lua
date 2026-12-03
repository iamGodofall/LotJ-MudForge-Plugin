-- UI-12 chat tabs (src/domain/chat-tabs.lua): the RP LOG filter tabs the
-- player defines. ALL is fixed; every other tab shows one or more channels.
local tabs = dofile("src/domain/chat-tabs.lua")

local function ids(list)
  local out = {}
  for _, tab in ipairs(list) do out[#out + 1] = tab.id end
  return table.concat(out, ",")
end

do
  local list = tabs.normalize(nil)
  assert(ids(list) == "local,tell,clan,commnet,ooc", "no saved tabs: the deck's own")
  assert(list[1].name == nil and list[1].channels[1] == "local" and #list[1].channels == 1)
  list[1].channels[1] = "ooc"
  assert(tabs.normalize(nil)[1].channels[1] == "local", "defaults are copied, never shared")
  assert(ids(tabs.normalize({ tabs = "x" })) == ids(tabs.normalize({})), "a broken table: the defaults")
  print("PASS: without saved tabs the RP LOG keeps SAY, TELL, CLAN, CN0, OOC")
end

do
  local list = tabs.normalize({ tabs = {
    { id = "t1", name = "  rp chatter and more  ", channels = { "ooc", "local", "local", "imm", 7 } },
    { id = "all", channels = { "local" } }, { id = "tell:rojan", channels = { "tell" } },
    { id = "t1", channels = { "clan" } }, { id = "bad id", channels = { "clan" } },
    { id = "t2", channels = {} }, { id = "t3" }, "x",
    { id = "clan", name = 5, channels = { "clan" } },
  } })
  assert(ids(list) == "t1,clan", "ALL, person tabs, repeats, bad ids and empty tabs are dropped")
  assert(list[1].name == "rp chatter a", "a name is trimmed to " .. tabs.MAX_NAME .. " letters")
  assert(table.concat(list[1].channels, ",") == "local,ooc", "known channels, once each, in deck order")
  assert(list[2].name == nil, "a name that is not text: the default label")
  local many = {}
  for i = 1, 20 do many[i] = { id = "t" .. i, channels = { "local" } } end
  assert(#tabs.normalize({ tabs = many }) == tabs.MAX_TABS)
  print("PASS: saved tabs are checked: names, channels, ids and count")
end

do
  local list = tabs.normalize({ tabs = {
    { id = "t1", name = "RP", channels = { "local", "tell" } }, { id = "ooc", channels = { "ooc" } } } })
  assert(table.concat(tabs.tabsOf("tell", list), ",") == "t1")
  assert(#tabs.tabsOf("clan", list) == 0 and #tabs.tabsOf(nil, list) == 0, "no tab: only ALL shows it")
  assert(tabs.color(list[1]) == "amber" and tabs.color(list[2]) == "blue" and tabs.color({}) == "blue")
  assert(tabs.find(list, "ooc") == list[2] and tabs.find(list, "x") == nil)
  assert(tabs.nextId(list) == "t2" and tabs.nextId({}) == "t1")
  assert(tabs.changed(tabs.normalize(nil)) == 0, "the defaults: nothing changed")
  assert(tabs.changed(list) == 5, "t1 new, ooc kept, local/tell/clan/commnet gone: 5")
  local renamed = tabs.normalize(nil); renamed[2].name = "TELLS"
  assert(tabs.changed(renamed) == 1)
  local mixed = tabs.normalize(nil); mixed[3].channels = { "tell", "clan" }
  assert(tabs.changed(mixed) == 1)
  print("PASS: a channel's tabs, a tab's colour, new ids and what differs from the defaults")
end
