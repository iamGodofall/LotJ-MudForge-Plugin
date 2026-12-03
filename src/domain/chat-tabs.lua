-- Chat tabs (UI-12): the RP LOG filter tabs, player-defined. Pure.
-- ALL is fixed and never stored. Every other tab has an id, an optional
-- plain-text name (nil: the deck's own label, deck.filter.<id>) and one or
-- more channels, so one tab can show SAY and TELL together. Person tabs
-- (tell:<name>, DECK-21) stay dynamic in the deck and are never stored.
-- A channel that no tab holds shows only under ALL.

local CHANNELS = { "local", "tell", "clan", "commnet", "ooc" }
local COLORS = { ["local"] = "amber", tell = "blue", clan = "green", commnet = "blue", ooc = "blue" }
local MAX_TABS, MAX_NAME = 8, 12

local function defaults()
  local out = {}
  for _, channel in ipairs(CHANNELS) do out[#out + 1] = { id = channel, channels = { channel } } end
  return out
end

-- channels(list): the known channels of list, once each, in deck order.
local function channels(list)
  local want, out = {}, {}
  for _, channel in ipairs(type(list) == "table" and list or {}) do want[channel] = true end
  for _, channel in ipairs(CHANNELS) do
    if want[channel] then out[#out + 1] = channel end
  end
  return out
end

local function name(value)
  if type(value) ~= "string" then return nil end
  value = value:gsub("^%s+", ""):gsub("%s+$", ""):sub(1, MAX_NAME):gsub("%s+$", "")
  if value == "" then return nil end
  return value
end

-- normalize(saved) -> the tab list from a stored { tabs = { ... } }, checked.
local function normalize(saved)
  if type(saved) ~= "table" or type(saved.tabs) ~= "table" then return defaults() end
  local out, seen = {}, { all = true }
  for _, tab in ipairs(saved.tabs) do
    if type(tab) == "table" and type(tab.id) == "string" and tab.id:match("^%w+$") and not seen[tab.id] then
      local list = channels(tab.channels)
      if #list > 0 and #out < MAX_TABS then
        seen[tab.id] = true
        out[#out + 1] = { id = tab.id, name = name(tab.name), channels = list }
      end
    end
  end
  return out
end

local function find(list, id)
  for _, tab in ipairs(list) do
    if tab.id == id then return tab end
  end
  return nil
end

-- tabsOf(channel, list) -> the ids of the tabs that show channel.
local function tabsOf(channel, list)
  local out = {}
  for _, tab in ipairs(list) do
    for _, each in ipairs(tab.channels) do
      if each == channel then out[#out + 1] = tab.id; break end
    end
  end
  return out
end

-- color(tab): the key colour of its first channel.
local function color(tab)
  return COLORS[(tab.channels or {})[1]] or "blue"
end

local function nextId(list)
  local n = 1
  while find(list, "t" .. n) do n = n + 1 end
  return "t" .. n
end

-- changed(list) -> how many tabs differ from the defaults (new, gone or edited).
local function changed(list)
  local count = 0
  for _, base in ipairs(defaults()) do
    local tab = find(list, base.id)
    if not tab or tab.name ~= nil or table.concat(tab.channels, ",") ~= base.id then count = count + 1 end
  end
  for _, tab in ipairs(list) do
    if not COLORS[tab.id] then count = count + 1 end
  end
  return count
end

return {
  CHANNELS = CHANNELS, MAX_TABS = MAX_TABS, MAX_NAME = MAX_NAME,
  defaults = defaults, normalize = normalize, channels = channels, name = name, find = find,
  tabsOf = tabsOf, color = color, nextId = nextId, changed = changed,
}
