-- Application event bus (FND-03). The composition root (src/lotj.lua) turns
-- each MudForge hook and GMCP package into one event; modules subscribe to
-- what they need instead of calling each other's globals.
--   subscribe(name, fn) -> unsubscribe()   fn receives the publish arguments
--   publish(name, ...) -> false when any subscriber returned false, else true
-- Subscribers run in subscription order. One that errors is reported through
-- ports.report(name, message) and does not stop the others.

local function new(ports)
  ports = ports or {}
  local lists = {}

  local function subscribe(name, fn)
    assert(type(name) == "string" and type(fn) == "function", "subscribe(name, fn)")
    local list = lists[name] or {}
    lists[name] = list
    local entry = { fn = fn }
    list[#list + 1] = entry
    return function()
      for index, item in ipairs(list) do
        if item == entry then table.remove(list, index) return end
      end
    end
  end

  local function publish(name, ...)
    local keep = true
    local list = lists[name]
    if not list then return keep end
    local snapshot = {}
    for index, item in ipairs(list) do snapshot[index] = item end
    for _, item in ipairs(snapshot) do
      local ok, result = pcall(item.fn, ...)
      if not ok then
        if ports.report then ports.report(name, tostring(result)) end
      elseif result == false then
        keep = false
      end
    end
    return keep
  end

  return { subscribe = subscribe, publish = publish }
end

return { new = new }
