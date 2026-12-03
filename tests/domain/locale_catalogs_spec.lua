-- I18N-02: every text a domain catalog keeps in English has its pt-BR entry
-- (the use case looks it up by key, with the English as default).
local PT = dofile("src/domain/locale-pt-BR.lua")
local Tutorial = dofile("src/domain/tutorial.lua")

local missing = {}
local function need(key) if type(PT[key]) ~= "string" or PT[key] == "" then missing[#missing + 1] = key end end

for _, step in ipairs(Tutorial.STEPS) do
  need("tutorial." .. step.id .. ".title")
  need("tutorial." .. step.id .. ".body")
  for index in ipairs(step.actions) do need("tutorial." .. step.id .. "." .. index) end
end
assert(#missing == 0, "pt-BR lacks: " .. table.concat(missing, ", "))
print("PASS: every tutorial step has its pt-BR text")

-- The deck view: every catalog entry the use case looks up by id.
local Deck = dofile("src/domain/deck.lua")
for _, list in ipairs({ Deck.ACTIONS, Deck.LOOK_KEYS, Deck.PILOT, Deck.HELM, Deck.RADAR }) do
  for _, key in ipairs(list) do
    need("deck.act." .. key.id)
    if key.hint then need("deck.act." .. key.id .. ".hint") end
  end
end
for _, swap in pairs(Deck.POSTURE) do need("deck.posture." .. swap.posture) end
for _, station in ipairs(Deck.STATIONS) do need("deck.station." .. station.id) end
for _, filter in ipairs(Deck.FILTERS) do need("deck.filter." .. filter.id) end
for channel in pairs(Deck.TAGS) do need("deck.tag." .. channel) end
for _, mode in ipairs(Deck.MODES) do need("deck.mode." .. mode.id) end
for dir in pairs(Deck.DIRECTIONS) do need("deck.dir." .. dir) end
for place, tabs in pairs(Deck.PANES) do
  for _, tab in ipairs(tabs) do need("deck.pane." .. place .. "." .. tab.id) end
end
for _, id in ipairs({ "hull", "shield", "energy" }) do need("deck.sys." .. id) end
for _, id in ipairs({ "helm", "hp", "move", "force", "botting", "time", "tone", "ambience", "ooc", "comm", "commLocked" }) do
  need("deck.top." .. id)
end
for _, id in ipairs({ "datapad", "comms", "map", "inventory", "help", "auto" }) do
  need("deck.dock." .. id); need("deck.dock." .. id .. ".hint")
end
for _, shortcut in ipairs(Deck.SHORTCUTS) do need("deck.shortcut." .. shortcut.id) end
assert(#missing == 0, "pt-BR lacks: " .. table.concat(missing, ", "))
print("PASS: every deck view catalog entry has its pt-BR text")

for _, entry in ipairs(dofile("src/domain/holomap.lua").LEGEND) do need("map.legend." .. entry.symbol) end
assert(#missing == 0, "pt-BR lacks: " .. table.concat(missing, ", "))
print("PASS: every holomap legend entry has its pt-BR text")
