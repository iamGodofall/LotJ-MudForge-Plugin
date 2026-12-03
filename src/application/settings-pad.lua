-- Settings pad use case (UI-12): the plugin switches (src/domain/settings.lua)
-- as one view the SETTINGS pad draws, a toggle per switch, and RESTORE
-- DEFAULTS. A switch changed anywhere else (lotj-set, the deck's AUTO panel)
-- redraws the pad, so it is always live.
-- ports: settings { get, set, reset, onChange }, rules (list), t(key, vars, default),
--        publish(message), show()

local function new(ports)
  local note = nil
  local busy = false

  local function say(key, default, vars)
    vars = vars or {}
    if ports.t then return ports.t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end

  local function view()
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
    return {
      event = "view", tab = "general",
      tabs = { { id = "general", label = say("settings.tab.general", "GENERAL") } },
      general = rows, changed = changed, note = note or false,
    }
  end

  local function publish()
    ports.publish(view())
    note = nil
  end

  -- Outside changes redraw; the pad's own changes draw once at the end.
  ports.settings.onChange("*", function()
    if not busy then publish() end
  end)

  local function unsaved()
    return say("settings.unsaved", "Not saved: it lasts until MudForge closes.")
  end

  local function toggle(key)
    busy = true
    local ok, reason = ports.settings.set(key, not ports.settings.get(key))
    busy = false
    if not ok then
      note = say("settings.unknown", "Unknown setting: %{key}", { key = tostring(key) })
    elseif reason == "unsaved" then
      note = unsaved()
    end
    publish()
  end

  local function reset()
    busy = true
    local changed, reason = ports.settings.reset()
    busy = false
    if reason == "unsaved" then
      note = unsaved()
    elseif #changed == 0 then
      note = say("settings.reset.none", "Every switch already has its default.")
    else
      note = say("settings.reset.done", "%{count} switches back to their defaults.", { count = #changed })
    end
    publish()
  end

  local function open()
    if ports.show then ports.show() end
    publish()
  end

  return { ready = publish, toggle = toggle, reset = reset, open = open, view = view }
end

return { new = new }
