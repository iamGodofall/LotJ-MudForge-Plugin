-- Settings pad use case (UI-12): one view the SETTINGS pad draws, in tabs.
-- GENERAL: the plugin switches (src/domain/settings.lua), a toggle each.
-- KEYS and TEXT (with the colours port): the action key colours and the text
-- colours (src/domain/ui-colors.lua), a pick and a default each.
-- RESTORE DEFAULTS restores the tab shown. A change made anywhere else
-- (lotj-set, the deck's AUTO panel) redraws the pad, so it is always live.
-- ports: settings { get, set, reset, onChange }, rules (list), t(key, vars, default),
--        publish(message), show(); optional colors { get, set, clear, reset,
--        onChange }, colorRules, themeVars() -> the deck theme's tokens;
--        chatTabs { list, add, rename, toggle, remove, reset, onChange } and
--        chatTabRules (src/domain/chat-tabs.lua): the CHAT tab, the RP LOG tabs

local NAMES = {
  amber = "AMBER KEYS", blue = "BLUE KEYS", green = "GREEN KEYS", red = "RED KEYS",
  paper = "GAME TEXT", cream = "HIGHLIGHTS", note = "LABELS", emote = "EMOTES",
}
-- The deck's own RP LOG labels (deck.filter.<id>) and line tags (deck.tag.<id>).
local FILTERS = { ["local"] = "SAY", tell = "TELL", clan = "CLAN", commnet = "CN0", ooc = "OOC" }
local TAGS = { ["local"] = "SAY", tell = "TELL", clan = "CLAN", commnet = "CN", ooc = "OOC" }

local function new(ports)
  local note = nil
  local busy = false
  local tab = "general"
  local colors = ports.colors
  local chat, chatRules = ports.chatTabs, ports.chatTabRules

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

  -- chatRows(): CHAT, one row per RP LOG tab: its name and a chip per channel.
  local function chatRows()
    local rows = {}
    for _, tab in ipairs(chat.list()) do
      local on, chips = {}, {}
      for _, channel in ipairs(tab.channels) do on[channel] = true end
      for _, channel in ipairs(chatRules.CHANNELS) do
        chips[#chips + 1] = { id = channel, label = say("deck.tag." .. channel, TAGS[channel]), on = on[channel] == true }
      end
      rows[#rows + 1] = { id = tab.id, name = tab.name or "", channels = chips,
        label = say("deck.filter." .. tab.id, FILTERS[tab.id] or tab.id:upper()) }
    end
    return rows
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
      if tab == "keys" or tab == "text" then out.changed = counts[tab] end
    end
    if chat then
      out.tabs[#out.tabs + 1] = { id = "chat", label = say("settings.tab.chat", "CHAT") }
      out.chat = chatRows()
      out.chatFull = #out.chat >= chatRules.MAX_TABS
      if tab == "chat" then out.changed = chatRules.changed(chat.list()) end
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
  if chat then chat.onChange(outside) end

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

  -- The CHAT tab's edits: one note when the use case refuses.
  local REFUSED = {
    full = { "settings.chat.full", "At most %{count} tabs." },
    last = { "settings.chat.last", "A tab shows at least one channel." },
  }
  local function chatDo(fn)
    local ok, reason = run(fn)
    local refused = not ok and REFUSED[reason]
    if refused then
      note = say(refused[1], refused[2], { count = chatRules.MAX_TABS })
    elseif reason == "unsaved" then
      note = unsaved()
    end
    publish()
  end
  local function chatAdd() chatDo(function() return chat.add() end) end
  local function chatRename(id, name) chatDo(function() return chat.rename(id, name) end) end
  local function chatToggle(id, channel) chatDo(function() return chat.toggle(id, channel) end) end
  local function chatRemove(id) chatDo(function() return chat.remove(id) end) end

  local function reset()
    if tab == "chat" then
      local count, reason = run(chat.reset)
      if reason == "unsaved" then
        note = unsaved()
      else
        note = count == 0 and say("settings.reset.chat.none", "The chat tabs already are the deck's own.")
          or say("settings.reset.chat", "Chat tabs back to the deck's own.")
      end
    elseif tab == "general" then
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
    if id == "general" or (colors and (id == "keys" or id == "text")) or (chat and id == "chat") then tab = id end
    publish()
  end

  local function open()
    if ports.show then ports.show() end
    publish()
  end

  return { ready = publish, toggle = toggle, reset = reset, open = open, view = view, tab = show,
    color = color, colorDefault = colorDefault,
    chatAdd = chatAdd, chatRename = chatRename, chatToggle = chatToggle, chatRemove = chatRemove }
end

return { new = new }
