-- Event feed use case (HUD-02). Ports: combat(line) and flight(line)
-- classifiers, publish(message) for the feed widget, now() in milliseconds,
-- terminal.hide()/show() for MudForge's built-in "terminal" widget,
-- t(key, vars, default) (optional, I18N-02) for the text items' `i18n` keys.
-- Messages: { event = "effect", effect }, { event = "toast", toast },
-- { event = "terminal", collapsed }.

local function new(deps)
  local rules, publish, now = deps.rules, deps.publish, deps.now
  local lastHp, lastToast, nextKey, collapsed = nil, nil, 1, false
  local t = deps.t or function(_, _, default) return default end

  -- tr(item): its text in the interface language.
  local function tr(item)
    if item and item.i18n then item.text = t(item.i18n, nil, item.text) end
    return item
  end

  local function effect(item)
    if item then publish({ event = "effect", effect = tr(item) }) end
  end

  local function toast(item)
    tr(item)
    local shown = rules.toast(lastToast, item, now(), nextKey)
    if not shown then return end
    if shown.key == nextKey then nextKey = nextKey + 1 end
    lastToast = shown
    publish({ event = "toast", toast = shown })
  end

  local function system(text, key) toast({ type = "toast", tone = "system", text = text, i18n = key }) end

  local app = {}

  function app.readLine(line)
    effect(rules.combat(deps.combat(line)))
    toast(rules.flight(deps.flight(line)))
  end

  function app.observeVitals(data)
    if type(data) ~= "table" or type(data.hp) ~= "number" then return end
    effect(rules.hpDrop(lastHp, data.hp))
    lastHp = data.hp
  end

  function app.connected() system("Connected", "feed.connected") end

  function app.disconnected()
    lastHp = nil
    system("Connection lost", "feed.lost")
  end

  function app.refresh() publish({ event = "terminal", collapsed = collapsed }) end

  -- Returns whether the terminal is now collapsed.
  function app.toggleTerminal()
    local ok
    if collapsed then ok = deps.terminal.show() else ok = deps.terminal.hide() end
    if ok ~= false then collapsed = not collapsed end
    app.refresh()
    return collapsed
  end

  function app.state() return { terminalCollapsed = collapsed } end

  -- say(key, default, vars): the text in the player's language (t, I18N-02), else the English here.
  local function say(key, default, vars)
    if deps.t then return deps.t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end
  function app.command(args)
    local word = (args or ""):match("^%s*(%S*)")
    if word == "terminal" then
      return { app.toggleTerminal() and say("feed.terminal.hidden", "terminal hidden") or say("feed.terminal.shown", "terminal shown") }
    end
    return { say("feed.terminal.usage", "lotj-feed terminal - hide or show the game terminal (the feed keeps the effects)") }
  end

  return app
end

return { new = new }
