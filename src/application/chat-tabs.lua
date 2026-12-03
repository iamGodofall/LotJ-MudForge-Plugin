-- Chat tabs use case (UI-12). Ports: rules (src/domain/chat-tabs.lua),
-- load() -> saved table or nil, save(values) -> boolean. Kept per world in
-- the lotj-chat-tabs table. Listeners run after each change, so the deck's
-- RP LOG tabs and the SETTINGS pad redraw at once.

local function new(ports)
  local rules = ports.rules
  local list = rules.normalize(ports.load())
  local listeners = {}

  local function store()
    local saved = ports.save({ tabs = list }) ~= false
    for _, listener in ipairs(listeners) do listener(list) end
    if not saved then return "unsaved" end
    return nil
  end

  -- add(name) -> the new tab's id (on SAY), or false + "full".
  local function add(name)
    if #list >= rules.MAX_TABS then return false, "full" end
    local id = rules.nextId(list)
    list[#list + 1] = { id = id, name = rules.name(name), channels = { "local" } }
    return id, store()
  end

  local function rename(id, name)
    local tab = rules.find(list, id)
    if not tab then return false, "unknown" end
    tab.name = rules.name(name)
    return true, store()
  end

  -- toggle(id, channel): the channel in or out of the tab; a tab keeps one.
  local function toggle(id, channel)
    local tab = rules.find(list, id)
    if not tab or #rules.channels({ channel }) == 0 then return false, "unknown" end
    local next, had = {}, false
    for _, each in ipairs(tab.channels) do
      if each == channel then had = true else next[#next + 1] = each end
    end
    if not had then next[#next + 1] = channel end
    if #next == 0 then return false, "last" end
    tab.channels = rules.channels(next)
    return true, store()
  end

  local function remove(id)
    for index, tab in ipairs(list) do
      if tab.id == id then
        table.remove(list, index)
        return true, store()
      end
    end
    return false, "unknown"
  end

  -- reset() -> how many tabs differed from the defaults[, "unsaved"].
  local function reset()
    local count = rules.changed(list)
    if count == 0 then return 0 end
    list = rules.defaults()
    return count, store()
  end

  return {
    list = function() return list end, add = add, rename = rename, toggle = toggle, remove = remove,
    reset = reset, onChange = function(listener) listeners[#listeners + 1] = listener end,
  }
end

return { new = new }
