-- Settings pad use case (UI-12): one view the SETTINGS pad draws, in tabs.
-- GENERAL: the plugin switches (src/domain/settings.lua), a toggle each.
-- KEYS and TEXT (with the colours port): the action key colours and the text
-- colours (src/domain/ui-colors.lua), a pick and a default each.
-- RESTORE DEFAULTS restores the tab shown. A change made anywhere else
-- (lotj-set, the deck's AUTO panel) redraws the pad, so it is always live.
-- ports: settings { get, set, reset, onChange }, rules (list), t(key, vars, default),
--        publish(message), show(); optional colors { get, set, clear, reset,
--        onChange }, colorRules, themeVars() -> the deck theme's tokens

local NAMES = {
  amber = "AMBER KEYS", blue = "BLUE KEYS", green = "GREEN KEYS", red = "RED KEYS",
  paper = "GAME TEXT", cream = "HIGHLIGHTS", note = "LABELS", emote = "EMOTES",
}

local function new(ports)
  local note = nil
  local busy = false
  local tab = "general"
  local colors = ports.colors

  local function say(key, default, vars)
    vars = vars or {}
    if ports.t then return ports.t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end

  local function general()
    local rows, changed = {}, 0
    for _, item in ipairs(ports.rules.list) do
      local on = ports.settings.get(item.key) == true
      if on ~= item.default then changed = changed + 1 end
      rows[#rows + 1] = {
        key = item.key, on = on, default = item.default,
        name = say("setting." .. item.key, item.name),
        label = say("setting." .. item.key .. ".label", item.label),
        tip = say("setting." .. item.key .. ".tip", item.tip),
      }
    end
    return rows, changed
  end

  -- palette(): the KEYS and TEXT rows with their names, and each group's count.
  local function palette()
    local rows = ports.colorRules.view(ports.themeVars(), colors.get())
    local counts = {}
    for _, group in ipairs({ "keys", "text" }) do
      counts[group] = 0
      for _, row in ipairs(rows[group]) do
        row.name = say("settings.color." .. row.id, NAMES[row.id])
        counts[group] = counts[group] + (row.changed and 1 or 0)
      end
    end
    return rows, counts
  end

  local function view()
    local rows, changed = general()
    local out = {
      event = "view", tab = tab, general = rows, changed = changed, note = note or false,
      tabs = { { id = "general", label = say("settings.tab.general", "GENERAL") } },
    }
    if colors then
      out.tabs[2] = { id = "keys", label = say("settings.tab.keys", "KEYS") }
      out.tabs[3] = { id = "text", label = say("settings.tab.text", "TEXT") }
      local list, counts = palette()
      out.keys, out.text = list.keys, list.text
      if tab ~= "general" then out.changed = counts[tab] end
    end
    return out
  end

  local function publish()
    ports.publish(view())
    note = nil
  end

  -- Outside changes redraw; the pad's own changes draw once at the end.
  local function outside() if not busy then publish() end end
  ports.settings.onChange("*", outside)
  if colors then colors.onChange(outside) end

  local function unsaved()
    return say("settings.unsaved", "Not saved: it lasts until MudForge closes.")
  end

  -- run(fn): fn's change without redrawing twice.
  local function run(fn)
    busy = true
    local a, b = fn()
    busy = false
    return a, b
  end

  local function toggle(key)
    local ok, reason = run(function() return ports.settings.set(key, not ports.settings.get(key)) end)
    if not ok then
      note = say("settings.unknown", "Unknown setting: %{key}", { key = tostring(key) })
    elseif reason == "unsaved" then
      note = unsaved()
    end
    publish()
  end

  local function color(group, id, value)
    local ok, reason = run(function() return colors.set(group, id, value) end)
    if not ok then
      note = say("settings.color.bad", "Not a colour: %{value}", { value = tostring(value) })
    elseif reason == "unsaved" then
      note = unsaved()
    end
    publish()
  end

  local function colorDefault(group, id)
    local _, reason = run(function() return colors.clear(group, id) end)
    if reason == "unsaved" then note = unsaved() end
    publish()
  end

  local function reset()
    if tab == "general" then
      local changed, reason = run(ports.settings.reset)
      if reason == "unsaved" then
        note = unsaved()
      elseif #changed == 0 then
        note = say("settings.reset.none", "Every switch already has its default.")
      else
        note = say("settings.reset.done", "%{count} switches back to their defaults.", { count = #changed })
      end
    else
      local count, reason = run(function() return colors.reset(tab) end)
      if reason == "unsaved" then
        note = unsaved()
      elseif count == 0 then
        note = say("settings.reset.colors.none", "Every colour already has its default.")
      else
        note = say("settings.reset.colors", "%{count} colours back to their defaults.", { count = count })
      end
    end
    publish()
  end

  local function show(id)
    if id == "general" or (colors and (id == "keys" or id == "text")) then tab = id end
    publish()
  end

  local function open()
    if ports.show then ports.show() end
    publish()
  end

  return { ready = publish, toggle = toggle, reset = reset, open = open, view = view, tab = show,
    color = color, colorDefault = colorDefault }
end

return { new = new }
