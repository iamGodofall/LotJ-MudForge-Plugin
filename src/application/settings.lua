-- Settings use case (FND-06). Ports: rules (src/domain/settings.lua),
-- load() -> saved table or nil, save(values) -> boolean. MudForge's
-- loadTable/saveTable keep the table per world (per character), so each
-- character keeps its own switches. Listeners run after a change is stored.

local function new(ports)
  local rules = ports.rules
  local values = rules.merge(ports.load())
  local listeners = {}

  local function get(key) return values[key] end

  local function onChange(key, listener)
    listeners[#listeners + 1] = { key = key, run = listener }
  end

  -- set(key, value): false + "unknown" or "value" when nothing changes;
  -- true + "unsaved" when storage refused the write (kept for this session only).
  local function set(key, value)
    if not rules.known(key) then return false, "unknown" end
    if type(value) ~= "boolean" then return false, "value" end
    values[key] = value
    local saved = ports.save(values) ~= false
    for _, listener in ipairs(listeners) do
      local _ = listener.key == key and listener.run(value)
    end
    if not saved then return true, "unsaved" end
    return true
  end

  -- describe(): one "key=on|off · label" line per setting, in order.
  local function describe()
    local lines = {}
    for _, item in ipairs(rules.list) do
      lines[#lines + 1] = ("%s=%s · %s"):format(item.key, values[item.key] and "on" or "off", item.label)
    end
    return lines
  end

  -- command("key on"): the lotj-set text command. Returns the lines to print.
  local function command(text)
    -- The MudForge guide passes a string; accept a word list too.
    if type(text) == "table" then text = table.concat(text, " ") end
    local key, word = tostring(text or ""):match("^%s*(%S*)%s*(%S*)")
    if key == "" then return describe() end
    local value = rules.parse(word)
    if value == nil and word ~= "" then return { "valor inválido: " .. word .. " (use on ou off)" } end
    if value == nil then value = not values[key] end
    local ok, reason = set(key, value)
    if ok and reason == "unsaved" then
      return { ("%s=%s · não salvo: vale só até fechar o MudForge"):format(key, value and "on" or "off") }
    end
    if ok then return { ("%s=%s"):format(key, value and "on" or "off") } end
    return { "ajuste desconhecido: " .. key .. " (" .. reason .. ")", "use lotj-set para ver a lista" }
  end

  return { get = get, set = set, onChange = onChange, describe = describe, command = command }
end

return { new = new }
