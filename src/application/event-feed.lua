-- Event feed use case (HUD-02). Ports: combat(line) and flight(line)
-- classifiers, publish(message) for the feed widget, now() in milliseconds,
-- terminal.hide()/show() for MudForge's built-in "terminal" widget.
-- Messages: { event = "effect", effect }, { event = "toast", toast },
-- { event = "terminal", collapsed }.

local function new(deps)
  local rules, publish, now = deps.rules, deps.publish, deps.now
  local lastHp, lastToast, nextKey, collapsed = nil, nil, 1, false

  local function effect(item)
    if item then publish({ event = "effect", effect = item }) end
  end

  local function toast(item)
    local shown = rules.toast(lastToast, item, now(), nextKey)
    if not shown then return end
    if shown.key == nextKey then nextKey = nextKey + 1 end
    lastToast = shown
    publish({ event = "toast", toast = shown })
  end

  local function system(text) toast({ type = "toast", tone = "system", text = text }) end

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

  function app.connected() system("Connected") end

  function app.disconnected()
    lastHp = nil
    system("Connection lost")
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

  function app.command(args)
    local word = (args or ""):match("^%s*(%S*)")
    if word == "terminal" then
      return { app.toggleTerminal() and "terminal hidden" or "terminal shown" }
    end
    return { "lotj-feed terminal - hide or show the game terminal (the feed keeps the effects)" }
  end

  return app
end

return { new = new }
