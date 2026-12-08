-- Fixed deck use case: gathers what the rest of the plugin already knows
-- (vitals, ship, opponent, flight state, target, radar, room, holomap, chat)
-- and publishes the deck view (preview: scripts/dev/build_preview.py); turns the deck's keys into
-- game commands, command-bar prefills and floating windows. Game lines are
-- the own terminal's (src/application/terminal.lua): the deck only tags the
-- chat lines it shows in the RP LOG.
-- ports:
--   rules    src/domain/deck.lua
--   publish(message)   { event = "view", view } | { event = "tag", ... } | { event = "prefill", text }
--                      | { event = "holocast", cast } | { event = "holocasts", casts } (COMMS-04)
--                      | { event = "tip", id, text } (COMMS-05)
--   send(command) -> true when sent
--   open(window) -> true when a window opened: "nav" | "systems" | "datapad" | "comms" | "map"
--   walk(vnum)         a holomap room clicked: walk there
--   floor(z)           a holomap floor chosen
--   recenter()         the holomap back on the player's floor
--   schedule(ms, fn) -> cancel | nil   timers (LOOKING AT closes its capture)
--   isPrompt(line) -> true for a game prompt (ends a LOOKING AT capture)
--   allowed(id) -> true | false | "unknown"   the action requirements check
--                      (optional; a key it answers false for is not shown)
--   pane() -> id | nil, savePane(id)   the narrow deck's pane, kept per character (optional)
--   me() -> the character's name (GMCP Char.Info; optional): looking at yourself
--   hints(lines) -> { { label, command | prefill } }   the commands a room's text suggests
--                      (src/domain/room-hints.lua, ROOM-07; optional)
--   hailOp(op, a) -> true   the HAIL screen (src/application/hail.lua): "open" | "close" | "go" index (optional)
--   entity(choice) -> true   a HERE row's menu choice "<action>:<index>" (the room panel's menu)
--   t(key, vars, default) -> text (src/domain/i18n.lua; optional): the view's
--                      labels by key, the English of the catalogs as the default (I18N-02)
--   cockpit  src/domain/cockpit.lua (optional, SHIP-02): the canopy view in the pilot seat
--   skillBar src/domain/skill-bar.lua .new(data) and skills() -> the learned skills set
--            (game-state, from `practice`): the skills bar (DECK-27; both optional)
-- LOOKING AT: at most LOOK_LINES lines are taken, for at most LOOK_MS.
local LOOK_LINES, LOOK_MS = 30, 1500
-- COMMS-04: the broadcasts kept as projector chips until dismissed.
local CASTS = 6
-- DECK-21 · whispers: the last MAX_WHISPERS people whispered keep a tab and a mode.
local MAX_WHISPERS = 4
-- The top-bar items whose prompt word has a translation (deck.value.<id>.<word>).
local VALUES = { time = true, tone = true, ambience = true }

local function new(ports)
  local rules = ports.rules
  local state = { channel = "all", unread = {}, whispers = {}, weapon = rules.WEAPONS[1],
    pane = rules.pane(ports.pane and ports.pane()) or rules.PANE }

  local function now()
    return rules.context({ ship = state.ship, enemy = state.enemy, position = ports.position and ports.position() })
  end

  local function tr(key, vars, default)
    if ports.t then return ports.t(key, vars, default) end
    if not vars or type(default) ~= "string" then return default end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end
  local function copy(item)
    local out = {}
    for k, v in pairs(item) do out[k] = v end
    return out
  end
  -- autoTip(it, kind): UI-11, a tip for a key with none of its own, from
  -- what it does: the command it sends, the window it opens, the mode it sets.
  local function autoTip(it, kind)
    local does = it.does or {}
    it.does = nil
    if does.send then return tr("deck.key.sends.tip", { command = does.send }, 'Sends "%{command}" to the game.') end
    if does.prefill then
      return tr("deck.key.prefill.tip", { command = does.prefill }, 'Puts "%{command}" in the command bar for you to finish.')
    end
    if kind == "dock" then return tr("deck.dock.open.tip", { name = it.hint or it.label }, "Open or close the %{name}.") end
    if kind == "mode" then return tr("deck.mode.key.tip", { name = it.label }, "Command bar mode %{name}: what you type goes out with it.") end
    if kind == "pane" then return tr("deck.pane.tip", { name = it.label }, "Show %{name} on the main screen.") end
    return tr("deck.key.do.tip", { name = it.label }, "%{name}: do it now in the game.")
  end
  -- keyed(list, prefix, kind): keys with their label, hint and tip by id (the
  -- REST key's WAKE state by its own key, deck.posture.wake); every key gets a tip.
  local keyed
  function keyed(list, prefix, kind)
    local out = {}
    for i, item in ipairs(list) do
      local it, key = copy(item), item.posture and ("deck.posture." .. item.posture) or (prefix .. item.id)
      it.label = tr(key, nil, item.label)
      if item.hint then it.hint = tr(key .. ".hint", nil, item.hint) end
      if item.tip then it.tip = tr(key .. ".tip", nil, item.tip) else it.tip = autoTip(it, kind) end
      if item.menu then it.menu = keyed(item.menu, prefix, kind) end
      out[i] = it
    end
    return out
  end
  local function topView(context)
    local bar = rules.top(context, state)
    local items = {}
    for i, item in ipairs(bar.items) do
      local it = copy(item)
      -- I18N-02: a known prompt word (DAY, NONE, QUIET) in the language; others as sent.
      local value = item.value
      if VALUES[item.id] and type(value) == "string" then
        value = tr("deck.value." .. item.id .. "." .. value:lower(), nil, value)
      end
      it.label = tr("deck.top." .. item.id, { value = value, icon = item.icon }, item.label)
      if item.tip then it.tip = tr("deck.top." .. item.id .. ".tip", nil, item.tip) end
      items[i] = it
    end
    return { title = bar.title and tr("deck.top.helm", nil, bar.title), items = items }
  end
  local function systemsView()
    local systems = copy(rules.systems(state))
    local rows = systems.rows
    systems.rows = {}
    for i, row in ipairs(rows) do
      systems.rows[i] = copy(row)
      systems.rows[i].label = tr("deck.sys." .. row.id, nil, row.label)
    end
    return systems
  end
  local function roomView()
    local room = rules.room(state.room)
    if not room then return room end
    local exits = {}
    for i, exit in ipairs(room.exits) do
      exits[i] = copy(exit)
      exits[i].label = tr("deck.dir." .. exit.dir, nil, exit.label)
    end
    room.exits = exits
    room.hints = ports.hints and ports.hints(room.description) or {}
    return room
  end
  local function panesView(context)
    return keyed(rules.panes(context, state.pane), "deck.pane." .. context.place .. ".", "pane")
  end

  local function unreadTotal()
    local total = 0
    for _, count in pairs(state.unread) do total = total + count end
    return total
  end

  local function dock(place)
    local comlink = unreadTotal()
    local list = {
      { id = "datapad", label = "DP", hint = "datapad", color = "amber" },
      { id = "comms", label = "CM", hint = "comlink", color = "blue" },
    }
    if place == "ship" then
      list[#list + 1] = { id = "map", label = "MAP", hint = "ground map", color = "off" }
    else
      list[#list + 1] = { id = "inventory", label = "INV", hint = "inventory", color = "off" }
    end
    list[#list + 1] = { id = "help", label = "HELP", hint = "holocron", color = "blue",
      tip = "The Holocron: every game topic and the command keys of each console, searchable." }
    list[#list + 1] = { id = "auto", label = "AUTO", hint = "automations", color = "amber",
      tip = "Bot loops (research, ponder, study) and the plugin switches, as keys." }
    list[#list + 1] = { id = "settings", label = "SET", hint = "settings", color = "off",
      tip = "Settings: switches, key colours and text colours." }
    list = keyed(list, "deck.dock.", "dock")
    if comlink > 0 then list[2].label = list[2].label .. "·" .. comlink end
    return list
  end

  -- UI-12: the RP LOG tabs after ALL, each { id, name?, channels }: the
  -- player's (ports.chatTabs, src/application/chat-tabs.lua), else the deck's own.
  local builtIn = {}
  for _, filter in ipairs(rules.FILTERS) do builtIn[filter.id] = filter end
  local function tabList()
    if ports.chatTabs then return ports.chatTabs.list() end
    local out = {}
    for _, filter in ipairs(rules.FILTERS) do
      if filter.id ~= "all" then out[#out + 1] = { id = filter.id, channels = { filter.id } } end
    end
    return out
  end
  local function tabOf(id)
    for _, tab in ipairs(tabList()) do
      if tab.id == id then return tab end
    end
    return nil
  end
  local function holds(tab, channel)
    for _, each in ipairs(tab.channels) do
      if each == channel then return true end
    end
    return false
  end

  local function filters()
    local all = builtIn.all
    local out = { { id = "all", label = tr("deck.filter.all", nil, all.label), color = all.color,
      active = state.channel == "all", tip = tr("deck.filter.all.tip", nil, "Show every line in the RP LOG.") } }
    for _, tab in ipairs(tabList()) do
      local own = builtIn[tab.id]
      local count = state.unread[tab.id]
      -- A player's name is plain text; a tab without one keeps the deck's label.
      local label = tab.name or tr("deck.filter." .. tab.id, nil, own and own.label or tab.id:upper())
      out[#out + 1] = { id = tab.id, label = count and (label .. "·" .. count) or label,
        color = ports.chatTabRules and ports.chatTabRules.color(tab) or own and own.color or "blue",
        active = state.channel == tab.id, channels = tab.channels,
        tip = tr("deck.filter.tip", { name = label }, "Show only %{name} lines in the RP LOG.") }
    end
    for _, person in ipairs(state.whispers) do
      local count, label = state.unread[person.id], "@" .. person.name:upper()
      out[#out + 1] = { id = person.id, label = count and (label .. "·" .. count) or label,
        color = "blue", active = state.channel == person.id,
        tip = tr("deck.filter.with.tip", { name = person.name }, "Tells with " .. person.name .. ": click to whisper") }
    end
    return out
  end
  -- modes(): the command bar's modes, then TELL <NAME> for each person whispered.
  local function modes()
    local out = keyed(rules.MODES, "deck.mode.", "mode")
    for _, person in ipairs(state.whispers) do
      out[#out + 1] = { id = person.id, label = tr("deck.mode.tell", nil, "TELL") .. " " .. person.name:upper(),
        prefix = "tell " .. person.name .. " " }
    end
    return out
  end
  local function whispered(id)
    for i, person in ipairs(state.whispers) do if person.id == id then return person, i end end
    return nil
  end

  local function stations()
    local out = {}
    for _, station in ipairs(rules.STATIONS) do
      out[#out + 1] = { id = station.id, label = tr("deck.station." .. station.id, nil, station.label), active = station.id == "pilot" }
    end
    return out
  end

  -- LOOKING AT: the parts, who it is (src/domain/deck.lua lookWho) and the
  -- title: your own name when you look at yourself.
  local function lookView()
    local look = state.look
    if not look then return false end
    local parts = rules.lookParts(look.lines)
    local me = ports.me and ports.me()
    local who = rules.lookWho(look.name, parts, me)
    return { name = who == "self" and me or look.name, lines = look.lines, raws = look.raws, parts = parts, who = who or false }
  end

  -- SHIP-02 · the cockpit: the heading comes from the ship's moves (radar
  -- positions) or a FACE, and is forgotten off the seat or out of space.
  local function cockpitView(context)
    local rules2 = ports.cockpit
    if not rules2 or context.place ~= "ship" then return false end
    local target = state.target
    local name = target and (target.status == "selected" or target.status == "sent") and target.name or nil
    return rules2.view({ piloting = context.piloting, space = context.space, heading = state.heading,
      source = state.headingSource, blips = rules.radar(state.position, state.contacts, name),
      speed = rules.systems(state).speed })
  end

  -- DECK-27: the learned live-use skills by class, the class names by key.
  local function learned() return ports.skills and ports.skills() end
  local function skillsView()
    if not ports.skillBar then return {} end
    local groups = ports.skillBar.bar(learned(), now())
    for _, group in ipairs(groups) do group.label = tr("deck.skills.class." .. group.id, nil, group.class) end
    return groups
  end

  -- NAV-07: the CHAFF key stays lit while the chaff is out (flight-status.lua).
  local function chaffLit(keys)
    local out = state.flight and state.flight.chaff == true
    for _, key in ipairs(keys) do if key.id == "chaff" then key.active = out end end
    return keys
  end

  local function view()
    local context = now()
    local look = lookView()
    local target = state.target
    local targetName = target and (target.status == "selected" or target.status == "sent") and target.name or nil
    return {
      place = context.place, combat = context.combat,
      top = topView(context),
      keys = keyed(rules.keys(context, ports.allowed), "deck.act."), helmKeys = keyed(rules.helmKeys(context, ports.allowed), "deck.act."),
      -- SAYTO / TELL / GIVE: only for another person (DECK-11).
      lookKeys = look and look.who == "person" and keyed(rules.lookKeys(context, ports.allowed), "deck.act.") or {},
      radarKeys = chaffLit(keyed(rules.radarKeys(context, ports.allowed), "deck.act.")),
      skills = skillsView(),
      stations = stations(),
      room = roomView(),
      map = state.map or false, places = rules.places(state.map),
      systems = systemsView(), throttle = context.piloting and context.space,
      contacts = rules.radar(state.position, state.contacts, targetName),
      -- UI-09: a contact row's menu (right click, long press, ContextMenu key).
      contactMenu = context.place == "ship"
        and keyed(rules.contactMenu(context, ports.cockpit and ports.cockpit.contactMenu(context)), "deck.contactmenu.") or {},
      target = target or false,
      cockpit = cockpitView(context),
      look = look,
      character = state.character or false,
      automation = state.automation or false,
      hail = state.hail or false,
      -- PEEK on an exit is `scan <dir>`: a skill (live: "Huh?" without it).
      peek = not ports.allowed or ports.allowed("scan") ~= false,
      enemy = state.enemy or false,
      weapon = state.weapon, weapons = rules.WEAPONS,
      filters = filters(), channel = state.channel,
      modes = modes(),
      dock = dock(context.place),
      pane = state.pane, panes = panesView(context),
    }
  end
  -- PERF-02: inside batch(fn) a refresh only marks the view as changed; the
  -- outermost batch publishes it once (one GMCP packet updates several parts).
  local held, dirty = 0, false
  local function refresh()
    if held > 0 then dirty = true; return end
    dirty = false
    ports.publish({ event = "view", view = view() })
  end
  local function batch(fn)
    held = held + 1
    local ok, err = pcall(fn)
    held = held - 1
    if held == 0 and dirty then refresh() end
    if not ok then error(err, 0) end
  end

  local api = {}
  -- relabel(): the view again, after a language change (lotj-lang).
  api.relabel = refresh
  function api.vitals(v) state.vitals = v; refresh() end
  -- prefill(text): put text in the command bar.
  function api.prefill(text) ports.publish({ event = "prefill", text = text }) end
  -- character(view): the CHARACTER panel (src/application/character.lua).
  function api.character(v) state.character = v; refresh() end
  -- characterOp(op, a, b): a panel control: "open" tab | "close" | "tab" id |
  -- "refresh" | "act" kind key.
  function api.characterOp(op, a, b)
    local panel = ports.character
    if not panel then return false end
    if op == "open" then return panel.open(a) == true end
    if op == "close" then panel.close(); return true end
    if op == "tab" then return panel.select(a) == true end
    if op == "refresh" then return panel.refresh() == true end
    if op == "act" then return panel.act(a, b) == true end
    return false
  end
  -- automation(view): the AUTO panel (src/application/automation.lua).
  function api.automation(v) state.automation = v; refresh() end
  -- autoOp(op, a): an AUTO panel control: "open" | "close" | "loop" id |
  -- "stop" | "continue" | "toggle" key.
  function api.autoOp(op, a)
    return ports.autoOp ~= nil and ports.autoOp(op, a) == true
  end
  -- hail(view): the HAIL screen (ROOM-06, src/application/hail.lua).
  function api.hail(v) state.hail = v; refresh() end
  -- hailOp(op, a): a HAIL screen control: "open" (REFRESH) | "close" | "go" index.
  function api.hailOp(op, a)
    return ports.hailOp ~= nil and ports.hailOp(op, a) == true
  end
  -- botting(on): the game's bot flag (GMCP Char.Info.botting).
  function api.botting(on) state.botting = on == true; refresh() end
  -- prompt(info): what the prompt told (src/domain/prompt-info.lua); redrawn only when it changed.
  function api.prompt(info)
    if type(info) ~= "table" then return end
    local old, changed = state.prompt or {}, false
    local merged = {}
    for key, value in pairs(old) do merged[key] = value end
    for key, value in pairs(info) do
      if merged[key] ~= value then merged[key], changed = value, true end
    end
    state.prompt = merged
    if changed then refresh() end
  end
  -- comm(data): GMCP Char.Chat (commChannel, commEncrypt).
  function api.comm(data)
    if type(data) ~= "table" then return end
    state.comm = { channel = data.commChannel and tostring(data.commChannel) or nil, encrypted = data.commEncrypt == true }
    refresh()
  end
  function api.ship(shipState, hud)
    state.ship, state.shipHud = shipState, hud
    if not (shipState and shipState.piloting and shipState.space) then
      state.heading, state.headingSource, state.lastPosition = nil, nil, nil
    end
    refresh()
  end
  function api.enemy(enemy) state.enemy = enemy; refresh() end
  function api.flight(flight) state.flight = flight; refresh() end
  function api.target(target) state.target = target; refresh() end
  function api.radar(position, contacts)
    state.position, state.contacts = position, contacts
    local rules2 = ports.cockpit
    if rules2 and type(position) == "table" then
      local moved = rules2.heading(state.lastPosition, position)
      if moved then state.heading, state.headingSource = moved, "move" end
      if moved or not state.lastPosition then
        state.lastPosition = { x = position.x, y = position.y, z = position.z }
      end
    end
    refresh()
  end
  function api.room(snapshot) state.room = snapshot; refresh() end
  function api.map(mapView) state.map = mapView; refresh() end

  -- chat(message, id): a classified chat message (src/domain/chat-line.lua)
  -- for game line `id`: the RP LOG tags that line with its channel.
  function api.chat(message, id)
    if type(message) ~= "table" then return end
    local name = rules.channel(message.channel)
    -- Every tab that shows the channel counts it, unless it is the one open.
    if name ~= "all" and state.channel ~= "all" then
      for _, tab in ipairs(tabList()) do
        if state.channel ~= tab.id and holds(tab, name) then state.unread[tab.id] = (state.unread[tab.id] or 0) + 1 end
      end
    end
    if message.channel == "broadcast" then api.holocast(message) end
    local person = name == "tell" and rules.partner(message.sender) or nil
    if person and whispered(person.id) and state.channel ~= person.id and state.channel ~= "all" then
      state.unread[person.id] = (state.unread[person.id] or 0) + 1
    end
    if id ~= nil then
      local short = rules.tag(name)
      ports.publish({ event = "tag", id = id, channel = name, tag = short and tr("deck.tag." .. name, nil, short) or "",
        sender = message.sender or "", text = message.text or "", with = person and person.key or nil })
    end
    refresh()
  end

  -- ONB-04 in the RP LOG: link(id, commands) makes game line id a link
  -- (datanet, changes, mail, note; src/application/game-links.lua);
  -- follow(id, index) sends one of that line's own commands, nothing else.
  -- The last LINKS links are kept, and relink() posts them again for a
  -- reloaded RP LOG.
  local LINKS = 200
  local links, linkOrder = {}, {}
  function api.link(id, commands)
    if id == nil or type(commands) ~= "table" or #commands == 0 then return end
    if not links[id] then linkOrder[#linkOrder + 1] = id end
    links[id] = commands
    while #linkOrder > LINKS do links[table.remove(linkOrder, 1)] = nil end
    ports.publish({ event = "link", id = id, commands = commands })
  end
  function api.follow(id, index)
    local list = links[tonumber(id)]
    local command = list and list[tonumber(index) or 1]
    return command ~= nil and ports.send(command) == true
  end
  function api.relink()
    for _, id in ipairs(linkOrder) do ports.publish({ event = "link", id = id, commands = links[id] }) end
  end

  -- COMMS-04: a broadcast projects from the top of the deck, then waits as a
  -- projector chip until the player dismisses it (uncast). The last CASTS
  -- are kept, newest first, and recast() posts them again for a reloaded page.
  local casts, castId = {}, 0
  function api.holocast(message)
    castId = castId + 1
    local cast = { id = castId, from = message.sender or "", text = message.text or "", private = message.private == true }
    table.insert(casts, 1, cast)
    if #casts > CASTS then table.remove(casts) end
    ports.publish({ event = "holocast", cast = cast })
  end
  function api.uncast(id)
    for index, cast in ipairs(casts) do
      if cast.id == tonumber(id) then table.remove(casts, index); return true end
    end
    return false
  end
  function api.recast() ports.publish({ event = "holocasts", casts = casts }) end

  -- COMMS-05: a game tip (src/domain/game-tip.lua) pops up over the RP LOG
  -- for a few seconds; game line `id` stays in the log.
  function api.tip(text, id)
    if type(text) ~= "string" or text == "" then return end
    ports.publish({ event = "tip", id = id, text = text })
  end

  function api.selectChannel(name)
    name = tostring(name or "all")
    if name ~= "all" and not tabOf(name) and not whispered(name) then name = "all" end
    state.channel = name
    state.unread[name] = nil
    refresh()
    -- A person's tab speaks to them: their TELL <NAME> mode.
    if whispered(name) then ports.publish({ event = "mode", id = name }) end
  end

  -- tabs(): UI-12, the player changed the chat tabs. A tab gone loses its
  -- count, and if it was open the RP LOG goes back to ALL.
  function api.tabs()
    for id in pairs(state.unread) do
      if not tabOf(id) and not whispered(id) then state.unread[id] = nil end
    end
    if state.channel ~= "all" and not tabOf(state.channel) and not whispered(state.channel) then state.channel = "all" end
    refresh()
  end

  -- whisper(name): TELL ▸ on a person (WHO, LOOKING AT): their TELL <NAME>
  -- mode and @NAME tab, opened. Nothing is sent; the player types the message.
  function api.whisper(name)
    local person = rules.partner(name)
    if not person then return false end
    if not whispered(person.id) then
      table.insert(state.whispers, person)
      if #state.whispers > MAX_WHISPERS then
        local gone = table.remove(state.whispers, 1)
        state.unread[gone.id] = nil
      end
    end
    api.selectChannel(person.id)
    return true
  end

  -- pane(id): the narrow deck's pane (UI-01), saved when it changes.
  function api.pane(id)
    id = rules.pane(id)
    if not id then return false end
    if id ~= state.pane then
      state.pane = id
      if ports.savePane then ports.savePane(id) end
    end
    refresh()
    return true
  end
  -- stepPane(n): the pane n tabs on (the plugin's shortcuts).
  function api.stepPane(n) return api.pane(rules.step(state.pane, n)) end

  -- key(id, arg): a left-panel or looking-at key.
  function api.key(id, arg)
    local action = rules.press(now(), id, arg, ports.allowed)
    if not action then return false end
    if id == "tell" and api.whisper(arg) then return true end
    if action.send then return ports.send(action.send) == true end
    ports.publish({ event = "prefill", text = action.prefill })
    return true
  end

  local function open(name)
    if ports.open then return ports.open(name) == true end
    return false
  end

  function api.station(id)
    for _, station in ipairs(rules.STATIONS) do
      if station.id == id and station.open then return open(station.open) end
    end
    return false
  end

  -- skill(id): a skills bar key: the skill's command, sent or prefilled.
  function api.skill(id)
    local action = ports.skillBar and ports.skillBar.press(learned(), id, now())
    if not action then return false end
    if action.send then return ports.send(action.send) == true end
    ports.publish({ event = "prefill", text = action.prefill })
    return true
  end

  function api.dock(id)
    if id == "inventory" then
      if ports.character then return ports.character.open("inventory") == true end
      return ports.send("inventory") == true
    end
    if id == "datapad" or id == "comms" or id == "map" or id == "help" or id == "settings" then return open(id) end
    if id == "auto" then return api.autoOp("open") end
    return false
  end

  -- Target panel: TARGET / FACE the locked ship, choose a weapon, FIRE it.
  local function targetName()
    local target = state.target
    return target and type(target.name) == "string" and target.name ~= "" and target.name or nil
  end
  -- lockTarget(name?): TARGET on the locked ship, or a radar contact clicked.
  function api.lockTarget(name)
    if type(name) ~= "string" or not name:match("%S") then name = targetName() end
    return name ~= nil and ports.send("target " .. name) == true
  end
  function api.face()
    local name = targetName()
    if not (name ~= nil and ports.send("face " .. name) == true) then return false end
    -- The canopy turns to it (SHIP-02), when the radar has it.
    for _, blip in ipairs(ports.cockpit and rules.radar(state.position, state.contacts, name) or {}) do
      local h = blip.target and ports.cockpit.toward(blip.dx, blip.dy, blip.dz)
      if h then state.heading, state.headingSource = h, "face" end
    end
    refresh()
    return true
  end
  -- contact(id, index): a CONTACTS row's menu choice on the index-th contact.
  function api.contact(id, index)
    local blip = rules.radar(state.position, state.contacts)[tonumber(index) or 0]
    local p = state.position or {}
    local at = blip and { x = (tonumber(p.x) or 0) + blip.dx, y = (tonumber(p.y) or 0) + blip.dy, z = (tonumber(p.z) or 0) + blip.dz }
    local context = now()
    local action = blip and rules.contact(context, id, blip.name, at, state.position)
    -- The canopy's contact commands (DOCK, BOARD, ...) on CONTACTS and the radar too.
    if blip and not action and ports.cockpit then
      for _, item in ipairs(ports.cockpit.contactMenu(context)) do
        if item.id == id then action = ports.cockpit.choose(id, blip.name) end
      end
    end
    if not action then return false end
    if action.send then return ports.send(action.send) == true end
    ports.publish({ event = "prefill", text = action.prefill })
    return true
  end
  -- cockpitMenu(choice): the canopy's right-click menu: "<id>", or
  -- "<id>:<n>" for the n-th contact of the canopy. Only what the menu offers now.
  function api.cockpitMenu(choice)
    local c = cockpitView(now())
    local id, index = tostring(choice):match("^([%w_]+):?(%d*)$")
    if not c or not id then return false end
    local offered = false
    for _, item in ipairs(index ~= "" and c.contactMenu or c.menu) do offered = offered or item.id == id end
    local blip = c.blips[tonumber(index) or 0]
    if not offered or (index ~= "" and not blip) then return false end
    local action = ports.cockpit.choose(id, blip and blip.name)
    if not action then return false end
    if action.send then return ports.send(action.send) == true end
    ports.publish({ event = "prefill", text = action.prefill })
    return true
  end
  function api.weapon(name)
    if not rules.fire(name) then return false end
    state.weapon = name
    refresh()
    return true
  end
  function api.fire() return ports.send(rules.fire(state.weapon)) == true end
  -- speed(value): the throttle released at value (at the controls, in space).
  function api.speed(value)
    local context = now()
    local current = rules.systems(state).speed
    if not (context.piloting and context.space) or not current then return false end
    local command = rules.speed(value, current.max)
    return command ~= nil and ports.send(command) == true
  end

  function api.hyperspace()
    if not (state.flight and state.flight.hyperReady) then return false end
    return ports.send("hyperspace") == true
  end

  -- exit(dir, peek): an exit row clicked (go) or its PEEK key (scan <dir>).
  function api.exit(dir, peek)
    if peek and ports.allowed and ports.allowed("scan") == false then return false end
    local command = rules.exit(dir, peek)
    return command ~= nil and ports.send(command) == true
  end

  -- hint(index): a key the room's text suggested (ROOM-07): sends it, or
  -- prefills a command that needs a place.
  function api.hint(index)
    local room = roomView()
    local hint = room and room.hints[tonumber(index) or 0]
    if not hint then return false end
    if hint.command then return ports.send(hint.command) == true end
    ports.publish({ event = "prefill", text = hint.prefill })
    return true
  end

  -- entity(choice): a HERE row's menu choice (ROOM-02), handled by the room panel.
  function api.entity(choice) return ports.entity ~= nil and ports.entity(choice) == true end

  function api.walk(vnum) if ports.walk then ports.walk(vnum) end end
  function api.floor(z) if ports.floor then ports.floor(z) end end
  function api.recenter() if ports.recenter then ports.recenter() end end

  -- LOOKING AT: a sent "look <name>" opens a capture; the answer's lines
  -- leave the RP LOG and stay in the panel until the next look.
  local capture
  local function endCapture()
    if not capture then return end
    if capture.cancel then capture.cancel() end
    capture = nil
    refresh()
  end
  function api.command(text)
    local name = rules.lookTarget(text)
    if not name then return false end
    endCapture()
    state.look = { name = name, lines = {}, raws = {} }
    capture = {}
    capture.cancel = ports.schedule and ports.schedule(LOOK_MS, function() capture.cancel = nil; endCapture() end) or nil
    refresh()
    return true
  end
  -- lookLine(line, raw) -> true when the line belongs to LOOKING AT (keep it off the RP LOG).
  -- raw is the line with its ANSI colours, for the panel.
  function api.lookLine(line, raw)
    if not capture or type(line) ~= "string" then return false end
    if ports.isPrompt and ports.isPrompt(line) then endCapture(); return false end
    -- The prompt ends the answer (LotJ: description, a blank line, what they
    -- wear). A blank line inside is a paragraph break; one before any answer is not ours.
    local blank = line:match("^%s*$") ~= nil
    if blank and #state.look.lines == 0 then return false end
    local lines = state.look.lines
    lines[#lines + 1] = blank and "" or line
    state.look.raws[#lines] = blank and "" or (type(raw) == "string" and raw or line)
    if #lines >= LOOK_LINES then endCapture() else refresh() end
    return true
  end

  api.ready = refresh
  -- refresh(): the known game state changed (a probe answered): redraw the keys.
  api.refresh = refresh
  api.batch = batch
  api.view = view
  return api
end

return { new = new }
