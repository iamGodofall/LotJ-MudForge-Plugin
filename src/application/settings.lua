-- Settings use case (FND-06). Ports: rules (src/domain/settings.lua),
-- load() -> saved table or nil, save(values) -> boolean. MudForge's
-- loadTable/saveTable keep the table per world (per character), so each
-- character keeps its own switches. Listeners run after a change is stored;
-- a "*" listener (the settings pad, UI-12) hears every key as (value, key).

local function new(ports)
  local rules = ports.rules
  local values = rules.merge(ports.load())
  local listeners = {}

  local function get(key) return values[key] end

  local function onChange(key, listener)
    listeners[#listeners + 1] = { key = key, run = listener }
  end

  -- notify(key, value): the key's listeners, then the "*" ones.
  local function notify(key, value)
    for _, listener in ipairs(listeners) do
      local _ = (listener.key == key or listener.key == "*") and listener.run(value, key)
    end
  end

  -- set(key, value): false + "unknown" or "value" when nothing changes;
  -- true + "unsaved" when storage refused the write (kept for this session only).
  local function set(key, value)
    if not rules.known(key) then return false, "unknown" end
    if type(value) ~= "boolean" then return false, "value" end
    values[key] = value
    local saved = ports.save(values) ~= false
    notify(key, value)
    if not saved then return true, "unsaved" end
    return true
  end

  -- reset(): every default back in one save (UI-12). Returns the keys that
  -- changed, and "unsaved" when storage refused the write.
  local function reset()
    local defaults, changed = rules.merge({}), {}
    for _, item in ipairs(rules.list) do
      if values[item.key] ~= defaults[item.key] then changed[#changed + 1] = item.key end
    end
    values = defaults
    local saved = ports.save(values) ~= false
    for _, key in ipairs(changed) do notify(key, values[key]) end
    if not saved then return changed, "unsaved" end
    return changed
  end

  -- say(key, default, vars): the text in the player's language (t, I18N-02), else the English here.
  local function say(key, default, vars)
    if ports.t then return ports.t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end
  -- describe(): one "key=on|off · label" line per setting, in order (the label by setting.<key>.label).
  local function describe()
    local lines = {}
    for _, item in ipairs(rules.list) do
      lines[#lines + 1] = ("%s=%s · %s"):format(item.key, values[item.key] and "on" or "off",
        say("setting." .. item.key .. ".label", item.label, {}))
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
    if value == nil and word ~= "" then return { say("set.invalid", "invalid value: %{word} (use on or off)", { word = word }) } end
    if value == nil then value = not values[key] end
    local ok, reason = set(key, value)
    if ok and reason == "unsaved" then
      return { say("set.unsaved", "%{key}=%{value} · not saved: it lasts until MudForge closes", { key = key, value = value and "on" or "off" }) }
    end
    if ok then return { ("%s=%s"):format(key, value and "on" or "off") } end
    return { say("set.unknown", "unknown setting: %{key} (%{reason})", { key = key, reason = reason }),
      say("set.list", "type lotj-set to see the list", {}) }
  end

  return { get = get, set = set, reset = reset, onChange = onChange, describe = describe, command = command }
end

return { new = new }
