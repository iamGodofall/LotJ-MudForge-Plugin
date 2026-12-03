-- Player colours use case (UI-12). Ports: rules (src/domain/ui-colors.lua
-- new(themes)), load() -> saved table or nil, save(values) -> boolean. Kept
-- per world in the lotj-colors table, like every LOTJ table. Listeners run
-- after each change, so the deck and pads repaint at once.

local function new(ports)
  local rules = ports.rules
  local values = rules.merge(ports.load())
  local listeners = {}

  local function known(group, id)
    local list = group == "keys" and rules.KEYS or group == "text" and rules.TEXT or nil
    for _, item in ipairs(list or {}) do if item.id == id then return true end end
    return false
  end

  -- store(): save and tell the listeners; "unsaved" when storage refused it.
  local function store()
    local saved = ports.save(values) ~= false
    for _, listener in ipairs(listeners) do listener(values) end
    if not saved then return "unsaved" end
    return nil
  end

  -- set(group, id, "#RRGGBB"): false + "unknown" or "value" when nothing changes.
  local function set(group, id, value)
    if not known(group, id) then return false, "unknown" end
    local pick = rules.merge({ [group] = { [id] = value } })[group][id]
    if not pick then return false, "value" end
    values[group][id] = pick
    local reason = store()
    return true, reason
  end

  -- clear(group, id): back to the theme's or the deck's own colour.
  local function clear(group, id)
    if not known(group, id) then return false, "unknown" end
    values[group][id] = nil
    local reason = store()
    return true, reason
  end

  -- reset(group): every pick of the group cleared in one save; returns how many.
  local function reset(group)
    local count = 0
    for _ in pairs(values[group] or {}) do count = count + 1 end
    if count == 0 then return 0 end
    values[group] = {}
    return count, store()
  end

  return {
    get = function() return values end, set = set, clear = clear, reset = reset,
    onChange = function(listener) listeners[#listeners + 1] = listener end,
  }
end

return { new = new }
