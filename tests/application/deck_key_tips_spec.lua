-- UI-11: every key the deck view hands the page carries a hover tip, in every
-- place (ground, ship, space, combat): action keys, their menus, the helm,
-- look and radar keys, the contact menu, chat filters, dock keys, pane tabs
-- and command modes. A key with no tip of its own gets one from what it does.
local rules = dofile("src/domain/deck.lua")
local app = dofile("src/application/deck.lua")

local published = {}
local deck = app.new({ rules = rules, publish = function(m) published[#published + 1] = m end,
  send = function() return true end, allowed = function() return true end })
local function view()
  for i = #published, 1, -1 do if published[i].event == "view" then return published[i].view end end
end

local LISTS = { "keys", "helmKeys", "lookKeys", "radarKeys", "contactMenu", "filters", "dock", "panes", "modes" }
local function check(where)
  local v, seen = view(), 0
  local function walk(list, path)
    for i, key in ipairs(list or {}) do
      seen = seen + 1
      assert(type(key.tip) == "string" and key.tip ~= "", ("%s: %s[%d] %s has no tip"):format(where, path, i, tostring(key.id)))
      if key.menu then walk(key.menu, path .. "." .. tostring(key.id)) end
    end
  end
  for _, name in ipairs(LISTS) do walk(v[name], name) end
  return seen
end

deck.ready()
deck.room({ name = "Hall | Spaceport", exits = { { dir = "north" } } })
local ground = check("ground")
deck.ship({ aboard = true, piloting = true, space = false }, {})
local ship = check("ship")
deck.ship({ aboard = true, piloting = true, space = true }, {})
deck.enemy({ name = "a pirate" })
local space = check("space, combat")
assert(ground > 10 and ship > 10 and space > 10, "the lists were not empty")
print("PASS: every deck key has a hover tip on the ground, aboard and in combat")

-- The generated tips say what the key does.
deck.ship(nil, nil)
local v = view()
local function find(list, id) for _, k in ipairs(list) do if k.id == id then return k end end end
assert(find(v.filters, "all").tip == "Show every line in the RP LOG.")
assert(find(v.filters, "clan").tip == "Show only CLAN lines in the RP LOG.")
assert(find(v.dock, "datapad").tip == "Open or close the datapad.")
assert(find(v.modes, "say").tip == "Command bar mode SAY: what you type goes out with it.")
local more = find(v.keys, "more")
assert(find(more.menu, "bank").tip == 'Sends "bank list" to the game.', find(more.menu, "bank").tip)
print("PASS: generated tips say what the key does")
