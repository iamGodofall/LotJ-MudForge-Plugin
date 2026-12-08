-- LOTJ Plugin for MudForge NextGen Runtime
-- Legacy of the Jedi MUD companion plugin

plugin = {
  id          = "lotj",
  name        = "LOTJ Companion",
  version     = "1.1.0",
  author      = "Sympath",
  description = "Legends of the Jedi companion: ship HUD and radar, galaxy map, room panel and mapper, combat feed, Comms Hub, Datapad and Holocron.",
  settings    = { saveState = true },
}

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local send = host.send or send
local executeCommand = host.executeCommand or executeCommand
local getSession = host.getSession or getSession
local hostAddTimer = host.addTimer or addTimer
-- addTimer(ms, callback, repeating): MudForge's, but only while the world is
-- connected. Called offline, MudForge starts nothing, returns "" and shows a
-- PLUGIN WARNING (live 2026-12-04: the deck's translator note at load went to
-- the RP LOG's batch timer). Offline it returns "" quietly, so every caller
-- takes its no-timer path (the RP LOG flushes at once).
local function addTimer(milliseconds, callback, repeating)
  local session = getSession and getSession()
  if not hostAddTimer or not session or not session.connected then return "" end
  return hostAddTimer(milliseconds, callback, repeating)
end
local removeTimer = host.removeTimer or removeTimer
local createWidget = host.createWidget or createWidget
local onGMCPUpdate = host.onGMCPUpdate or onGMCPUpdate
local registerWidgetEvent = host.registerWidgetEvent or registerWidgetEvent
local sendGMCP = host.sendGMCP or sendGMCP
local loadTable = host.loadTable or loadTable
local saveTable = host.saveTable or saveTable
local registerCommand = host.registerCommand or registerCommand
local addMacro = host.addMacro or addMacro
local enableMacro = host.enableMacro or enableMacro
local disableMacro = host.disableMacro or disableMacro
local hyperlink = host.hyperlink or hyperlink
local addTrigger = host.addTrigger or addTrigger
local enableTrigger = host.enableTrigger or enableTrigger
local disableTrigger = host.disableTrigger or disableTrigger
local setWidgetAppearance = host.setWidgetAppearance or setWidgetAppearance
local getWidgetSettings = host.getWidgetSettings or getWidgetSettings
local on = host.on or on

-- FND-03: root helpers are locals and modules talk through the event bus;
-- only MudForge hooks (init, onConnect, onLine, ...) and `plugin` are global.
local registerLOTJTheme, registerWidgetEvents, handleShipHUDClick, handleRadarClick, loadSavedState
local lotjThemeCommand
local consoleFrames -- src/adapters/ui/lotj-console-frames.lua, created in init
local deckApp -- src/application/deck.lua through the deck widget, created in init when the deck is on
local gameState -- src/application/game-state.lua: the facts the action requirements read
local events -- src/application/event-bus.lua, created in init
-- (init sets events.ptCommand(line) -> the English line for a Portuguese command word, or nil:
-- I18N-03; events.ptSpeech(line) -> true when free text went to be translated: I18N-04;
-- fields, not locals, because init is at Lua 5.1's 60-upvalue limit)

-- ── Widget IDs (created in init) ──────────────────────────────
local WIDGET_STATUS_BAR = nil
local WIDGET_COMMS_HUB  = nil
local WIDGET_SHIP_HUD   = nil
local WIDGET_SPACE_RADAR = nil
local WIDGET_DATAPAD    = nil
local WIDGET_EVENT_FEED = nil
local WIDGET_OPPONENT   = nil
local scrapperCockpit = nil
local targetCockpit = nil
local commsHub, chatLine
local comlinks -- COMMS-02: channel and code of each comlink, per character
local sessionLog -- UTIL-08: daily log of the game lines
local liveReadout -- UI-04: GMCP gauges on the station console
local settings, gmcpSupport -- FND-06 per-world switches, FND-04 GMCP negotiation
local flightStatus -- NAV-04..07: auto radar, HYPER, chaff, tab switching
local shipState -- NAV-10: aboard/piloting/space from the last Ship.Info (nil = unknown)
local stationConsole
local combatStats -- HUD-03: combatstats from combat lines and vitals
local eventFeed -- HUD-02: combat and flight events as on-screen effects
local opponentPanel -- HUD-04: Char.Enemy name, bar and quick actions
local ownTerminal -- own terminal component: game lines for the deck's centre panel
local loggedIn = false -- character GMCP seen on this connection (echo typed commands)
-- Every plugin command registered here shows in the RP LOG the same way:
-- the deck bar's submit already echoed it, one typed in MudForge's own prompt
-- is echoed when it runs (live 2026-12-03: /cgradient and /lotj-paste were not).
local hostRegisterCommand = registerCommand
registerCommand = function(name, handler, description)
  return hostRegisterCommand(name, function(args)
    if ownTerminal then ownTerminal.app.command(name, args) end
    return handler(args)
  end, description)
end
-- What the deck shares with the rest of init (one upvalue: Lua 5.1 allows 60):
--   shown() -> true while the deck (full or parts) is the player's screen
--   me      GMCP Char.Info name: LOOKING AT yourself shows it (DECK-11)
--   prefill(text) puts text in the command line the player sees
local deckLink = { shown = function() return false end }

-- The plugin's own messages: MudForge's terminal is under the deck, so each
-- one is also a note in the RP LOG.
local hostPrint = print
local function print(...)
  hostPrint(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
  if ownTerminal then ownTerminal.app.note(table.concat(parts, " ")) end
end

-- NAV-10: redraw the console's flight keys only when the ship state changes.
local function setShipState(state)
  local old = shipState
  shipState = state
  local a, b = old or {}, state or {}
  local changed = (old == nil) ~= (state == nil) or a.aboard ~= b.aboard or a.piloting ~= b.piloting or a.space ~= b.space
  if changed and stationConsole then stationConsole.regate() end
end

-- deckLink.prefill(text): the deck's CMD line while the deck is on (it hides
-- MudForge's prompt), else MudForge's own prompt. MudForge clears its prompt
-- once a typed command has run (live 2026-12-03: /lotj-paste left it empty),
-- so that prefill waits PREFILL_MS; the deck clears its line before it sends.
local PREFILL_MS = 60
function deckLink.prefill(text)
  if deckApp and deckLink.shown() then return deckApp.prefill(text) end
  local timer = addTimer and addTimer(PREFILL_MS, function() focusPrompt(text) end)
  if not timer or timer == "" then focusPrompt(text) end
end

local function sendGameCommand(command)
  local session = getSession()
  if not session or not session.connected then return false end
  send(command)
  focusPrompt()
  return true
end

local function scheduleNavigationReadout(milliseconds, callback)
  local timer = addTimer(milliseconds, callback)
  if not timer or timer == "" then
    callback()
    return nil
  end
  return function() removeTimer(timer) end
end

local roomPanel -- ROOM-01..04: room name, description, exits and movement state
local groundMapper -- ROOM-03: Room.Info automapper, amenities and click walk

-- ── Init: create all widgets ───────────────────────────────────
function init()
  -- Load sub-widget modules
  local statusBar = loadModule("src/adapters/ui/lotj-status-bar.lua")
  local shipHud = loadModule("src/domain/ship-hud.lua")
  local vitalsHud = loadModule("src/domain/vitals-hud.lua")
  local commsWidget = loadModule("src/adapters/ui/lotj-comms-hub.lua")
  local chatParser = loadModule("src/domain/chat-line.lua")
  local groundMap = loadModule("src/adapters/ui/lotj-ground-map.lua")
  local shipPosition = loadModule("src/domain/ship-position.lua")
  local radarScan = loadModule("src/domain/radar-scan.lua")
  local publicGalaxy = loadModule("src/domain/public-galaxy.lua")
  local cockpitApplication = loadModule("src/application/scrapper-cockpit.lua")
  local targetLock = loadModule("src/domain/target-lock.lua")
  local targetApplication = loadModule("src/application/target-cockpit.lua")
  local cockpitWidget = loadModule("src/adapters/ui/lotj-scrapper-cockpit.lua")
  local uiFont = loadModule("src/adapters/ui/lotj-ui-font.lua")
  local uiKit = loadModule("src/adapters/ui/lotj-ui-kit.lua")
  local windowDock = loadModule("src/adapters/ui/lotj-window-dock.lua")
  local launcherWidget = loadModule("src/adapters/ui/lotj-launcher.lua")
  local consoleSkin = loadModule("src/adapters/ui/lotj-console-skin.lua")
  local deckRules = loadModule("src/domain/deck.lua")
  local deckApplication = loadModule("src/application/deck.lua")
  local deckWidget = loadModule("src/adapters/ui/lotj-deck.lua")
  local cockpitRules = loadModule("src/domain/cockpit.lua")
  local skillBarRules = loadModule("src/domain/skill-bar.lua")
  local skillBarData = loadModule("src/domain/skill-bar-data.lua")
  local cockpitUi = loadModule("src/adapters/ui/lotj-cockpit.lua")
  -- ART-01: painted canopy frames over the SVG ones, per console. The CSS comes in parts, each under
  -- MudForge's 1 MB module file limit (scripts/ui/embed_canopy_art.py makes them).
  local canopyArt = loadModule("src/adapters/ui/lotj-canopy-art.lua")
  do  -- a block, so the parts take no slot in this function's 200 locals (Lua 5.4)
    local part1 = loadModule("src/adapters/ui/lotj-canopy-art-1.lua")
    local part2 = loadModule("src/adapters/ui/lotj-canopy-art-2.lua")
    canopyArt.css = part1 .. part2
  end
  local frames = loadModule("src/adapters/ui/lotj-console-frames.lua")
  -- Plugin widgets (ours and other plugins') keep their own look; only the
  -- client's built-in widgets get the console frame.
  consoleFrames = frames.new({
    setWidgetAppearance = setWidgetAppearance, getWidgetSettings = getWidgetSettings,
    own = function(id) return id:find("^plugin%-widget") ~= nil or id:find("^lotj%-") ~= nil end,
  })
  local datapadRules = loadModule("src/domain/datapad.lua")
  local datapadApplication = loadModule("src/application/datapad.lua")
  local datapadWidget = loadModule("src/adapters/ui/lotj-datapad.lua")
  local holocronCatalog = loadModule("src/domain/holocron-catalog.lua")
  local holocronRules = loadModule("src/domain/holocron.lua")
  local holocronApplication = loadModule("src/application/holocron.lua")
  local holocronWidget = loadModule("src/adapters/ui/lotj-holocron.lua")
  local tutorialRules = loadModule("src/domain/tutorial.lua")
  local tutorialApplication = loadModule("src/application/tutorial.lua")
  local tutorialWidget = loadModule("src/adapters/ui/lotj-tutorial.lua")
  local settingsPadApplication = loadModule("src/application/settings-pad.lua")
  local settingsPadWidget = loadModule("src/adapters/ui/lotj-settings-pad.lua")
  local consoleCatalog = loadModule("src/domain/console-catalog.lua")
  local commandForm = loadModule("src/domain/command-form.lua")
  local consoleApplication = loadModule("src/application/station-console.lua")
  local consoleWidget = loadModule("src/adapters/ui/lotj-station-console.lua")
  local liveRules = loadModule("src/domain/live-readout.lua")
  local liveApplication = loadModule("src/application/live-readout.lua")
  local settingsRules = loadModule("src/domain/settings.lua")
  local settingsApplication = loadModule("src/application/settings.lua")
  local gmcpSupportApplication = loadModule("src/application/gmcp-support.lua")
  local eventBus = loadModule("src/application/event-bus.lua")
  local gmcpBridge = loadModule("src/adapters/gmcp/gmcp-bridge.lua")
  local textLinks = loadModule("src/adapters/text/game-links.lua")
  local pluginFile = loadModule("src/adapters/host/plugin-file.lua")
  events = eventBus.new({ report = function(name, message) print("LOTJ · error in " .. name .. ": " .. message) end })
  local flightEvents = loadModule("src/domain/flight-events.lua")
  local flightApplication = loadModule("src/application/flight-status.lua")
  local flightGates = loadModule("src/domain/flight-gates.lua")
  local keyBindings = loadModule("src/domain/keybinds.lua")
  local keyApplication = loadModule("src/application/keybinds.lua")
  local gradientRules = loadModule("src/domain/gradient.lua")
  local terminalApplication = loadModule("src/application/terminal-tools.lua")
  local pasteRules = loadModule("src/domain/color-paste.lua")
  local galaxyRules = loadModule("src/domain/galaxy-systems.lua")
  local galaxyApplication = loadModule("src/application/galaxy-map.lua")
  local galaxyMarkers = loadModule("src/domain/galaxy-markers.lua")
  local combatLine = loadModule("src/domain/combat-line.lua")
  local combatStatsRules = loadModule("src/domain/combat-stats.lua")
  local combatStatsApplication = loadModule("src/application/combat-stats.lua")
  local eventFeedRules = loadModule("src/domain/event-feed.lua")
  local eventFeedApplication = loadModule("src/application/event-feed.lua")
  local eventFeedWidget = loadModule("src/adapters/ui/lotj-event-feed.lua")
  local opponentRules = loadModule("src/domain/opponent-panel.lua")
  local opponentApplication = loadModule("src/application/opponent-panel.lua")
  local opponentWidget = loadModule("src/adapters/ui/lotj-opponent.lua")
  local galaxyMap
  local comlinkRules = loadModule("src/domain/comlinks.lua")
  local linkRules = loadModule("src/domain/game-links.lua")
  local linkApplication = loadModule("src/application/game-links.lua")
  local logRules = loadModule("src/domain/session-log.lua")
  local logApplication = loadModule("src/application/session-log.lua")
  local comlinkApplication = loadModule("src/application/comlinks.lua")
  local i18nRules = loadModule("src/domain/i18n.lua")
  local i18nInterpolate = loadModule("src/domain/i18n-interpolate.lua")
  local localeEn = loadModule("src/domain/locale-en.lua")
  local localePtBr = loadModule("src/domain/locale-pt-BR.lua")
  local languageApplication = loadModule("src/application/language.lua")

  local i18n = i18nRules.new({ locales = { en = localeEn, ["pt-BR"] = localePtBr }, interpolate = i18nInterpolate })
  -- I18N-03: with pt-BR chosen, "olhar" is sent as "look" (src/domain/pt-commands.lua).
  local ptWords = loadModule("src/domain/pt-commands.lua")
  events.ptCommand = function(command) return i18n.locale() == "pt-BR" and ptWords.translate(command) or nil end
  -- FND-06: saved per world (loadTable/saveTable default scope).
  settings = settingsApplication.new({
    rules = settingsRules, t = i18n.t,
    load = function() return loadTable and loadTable("lotj-settings") end,
    save = function(values) return saveTable and saveTable("lotj-settings", values) end,
  })
  -- I18N-01: the interface language, saved per world like every LOTJ table
  -- (FND-06: never "global"). auto follows the locale the pages report; a
  -- change relabels every kit window at once.
  local language = languageApplication.new({
    detect = i18nRules.detect, known = i18n.known, t = i18n.t,
    load = function() return loadTable and loadTable("lotj-language") end,
    save = function(state) return saveTable and saveTable("lotj-language", state) end,
  })
  i18n.setLocale(language.resolved())
  uiKit.language({ lang = i18n.locale, strings = i18n.strings, t = i18n.t, detected = language.clientLocale })
  -- UI-10: list icons (game-icons.net subset) for pages built with icons = true.
  local listIcons = loadModule("src/adapters/ui/lotj-icons.lua")
  uiKit.icons(listIcons)
  -- UI-14 clean mode and UI-13 reading aid on every kit page and the deck, now and on each change.
  -- In a block: init() is at Lua 5.4's 200-local limit.
  do
    local function look() uiKit.look({ clean = settings.get("clean_mode"), read = settings.get("reading_aid") }) end
    look()
    settings.onChange("clean_mode", look)
    settings.onChange("reading_aid", look)
  end
  language.onChange(function(lang)
    i18n.setLocale(lang)
    uiKit.relabel()
    if events.ptTranslating then events.ptTranslating() end
  end)
  registerCommand("lotj-lang", function(args)
    for _, line in ipairs(language.command(args)) do print("LOTJ " .. line) end
  end, i18n.t("lang.help"))
  registerCommand("lotj-set", function(args)
    for _, line in ipairs(settings.command(args)) do print("LOTJ " .. line) end
  end, i18n.t("cmd.lotj-set"))
  -- DATA-02: with the player's consent (data_reports), items and ship models
  -- the plugin does not know are noted per world; lotj-data send makes the
  -- pre-filled GitHub issue links the player opens and submits by hand.
  local dataBacklogRules = loadModule("src/domain/data-backlog.lua")
  local dataBacklogApplication = loadModule("src/application/data-backlog.lua")
  local dataBacklog = dataBacklogApplication.new({
    rules = dataBacklogRules, version = plugin.version,
    load = function() return loadTable and loadTable("lotj-data-backlog") end,
    save = function(state) return saveTable and saveTable("lotj-data-backlog", state) end,
    consent = function() return settings.get("data_reports") end,
    setConsent = function(on) settings.set("data_reports", on) end,
    locale = i18n.locale,
    print = function(text) print("LOTJ data · " .. text) end,
    link = function(label, action, hint) return hyperlink and hyperlink(label, action, { hint = hint }) end,
  })
  settings.onChange("data_reports", dataBacklog.consentChanged)
  registerCommand("lotj-data", dataBacklog.command, i18n.t("cmd.lotj-data"))
  -- Asked once, after the character is in game (not lost in the login text).
  events.subscribe("gmcp:Char.Info", function() dataBacklog.start() end)
  -- FND-04: ask for Ship and Galaxy once per connection.
  gmcpSupport = gmcpSupportApplication.new({
    sendGMCP = function(package, payload) return sendGMCP and sendGMCP(package, payload) end,
  })

  -- UI-17: first places from the window's size (a 60/40 split on a wide window;
  -- inside a tablet's or a phone's window), src/domain/deck.lua startPlaces.
  local firstPlaces = deckRules.startPlaces(getWindowSize())
  local statusBarX, statusBarY = firstPlaces.statusBar.x, firstPlaces.statusBar.y
  local commsHubX, commsHubY = firstPlaces.commsHub.x, firstPlaces.commsHub.y
  local shipHudX, shipHudY = firstPlaces.shipHud.x, firstPlaces.shipHud.y
  local radarX, radarY = firstPlaces.radar.x, firstPlaces.radar.y
  local datapadX, datapadY = firstPlaces.datapad.x, firstPlaces.datapad.y

  -- Status Bar (HTML) — two-row layout: ship row (conditional) + vitals row
  WIDGET_STATUS_BAR = createWidget({
    type     = "html",
    name     = "lotj-status-bar",
    title    = "LOTJ Status Bar",
    position = { x = statusBarX, y = statusBarY },
    size     = { width = 320, height = 64 },
    zIndex   = 20,
    appearance = consoleSkin.appearance,
  })

  -- With the deck the pads open as just the pad: frameless floating windows,
  -- in the console of the deck theme (src/domain/deck-themes.lua `pad`).
  local deckThemes = loadModule("src/domain/deck-themes.lua")
  -- UI-12: the player's key and text colours over the deck theme, per world (lotj-colors).
  -- Modules in blocks: init() is at Lua 5.4's 200-local limit.
  local colorRules, colors
  do
    local uiColorRules = loadModule("src/domain/ui-colors.lua")
    local uiColorApplication = loadModule("src/application/ui-colors.lua")
    colorRules = uiColorRules.new(deckThemes)
    colors = uiColorApplication.new({ rules = colorRules,
      load = function() return loadTable and loadTable("lotj-colors") end,
      save = function(values) return saveTable and saveTable("lotj-colors", values) end })
  end
  -- UI-12: the RP LOG's chat tabs, the player's, per world (lotj-chat-tabs).
  local chatTabRules, chatTabs
  do
    local chatTabApplication = loadModule("src/application/chat-tabs.lua")
    local chatTabDomain = loadModule("src/domain/chat-tabs.lua")
    chatTabRules = chatTabDomain
    chatTabs = chatTabApplication.new({ rules = chatTabRules,
      load = function() return loadTable and loadTable("lotj-chat-tabs") end,
      save = function(values) return saveTable and saveTable("lotj-chat-tabs", values) end })
  end
  -- colorThemes: deckThemes whose get() lays the player's colours over the theme's vars.
  local colorThemes = {}
  for key, value in pairs(deckThemes) do colorThemes[key] = value end
  colorThemes.get = function(name)
    local theme, out = deckThemes.get(name), {}
    for key, value in pairs(theme) do out[key] = value end
    out.vars = colorRules.vars(theme.vars, colors.get(), { soft = settings.get("reading_aid") })
    return out
  end
  local pads = {}
  local padConsole = {} -- padConsole.id: the deck theme the pads show now
  local function padTheme(name)
    local key = deckThemes.id(name) or "neutral"
    uiKit.THEMES["deck-" .. key] = deckThemes.get(key).pad
    return "deck-" .. key
  end
  local padKit, padSkin = uiKit, consoleSkin
  -- UI-16: with the deck every pad floats inside the deck's page, moved by the
  -- page like the CHARACTER panel (src/adapters/ui/lotj-pad-host.lua). widgets:
  -- MudForge's widget calls, through the pad host for a pad's id.
  local padHost
  local padDeck -- the deck, once made: the page the pads float in
  local padHostModule = loadModule("src/adapters/ui/lotj-pad-host.lua")
  local widgets = padHostModule.native
  if settings.get("deck") then
    padHost = padHostModule.create({
      kit = uiKit,
      target = function() return padDeck and padDeck.padTarget() end,
      load = function() return loadTable and loadTable("lotj-pads") end,
      save = function(rects) if saveTable then saveTable("lotj-pads", rects) end end,
      -- QA-05: a pad's first open sits inside the deck, under the top bar and clear of the command bar.
      place = function(width, height)
        local win = getWindowSize()
        local inset = deckRules.inset(win.width, loadTable and loadTable("lotj-layout") or nil)
        return deckRules.padPlace(win, { width = width, height = height }, inset)
      end,
    })
    widgets = padHost.widgets
    local savedTheme = (loadTable and loadTable("lotj-layout") or {}).theme
    -- Navigation and the Comms Hub predate the kit: a frameless themed skin with a drag strip.
    padSkin = consoleSkin.themed(deckThemes.get(padTheme(savedTheme):sub(6)).pad)
    -- A plain copy: MudForge plugins have no metatables (guide: setmetatable does not exist).
    padKit = {}
    for key, value in pairs(uiKit) do padKit[key] = value end
    padConsole.id = savedTheme
    padKit.window = function(config)
      config.floating, config.theme = true, padTheme(savedTheme)
      -- A hidden pad's page loads (again) when shown, in the console it was
      -- made with, and misses the theme posts made meanwhile: its ready gets
      -- the current console (DECK-19 client check).
      local made
      local onMessage = config.onMessage
      config.onMessage = function(event, data)
        if event == "ready" and made then
          made.post({ event = "theme", vars = deckThemes.get(deckThemes.id(padConsole.id) or "neutral").pad })
        end
        if onMessage then onMessage(event, data) end
      end
      -- native: a window that must exist while the deck is off (the ◈ DECK key)
      -- stays a MudForge widget; every other pad floats inside the deck page.
      if config.native then made = uiKit.window(config) else made = padHost.window(config) end
      pads[#pads + 1] = made
      return made
    end
  end
  -- Comms Hub (HTML) — tabbed chat panel. Named "lotj-comms" (was
  -- "lotj-comms-hub"): a widget a player once docked keeps its tile under its
  -- name on every load and moveWidget can't move it, so the bare pad starts
  -- under a new name, floating (mudforge-feedback 4.4).
  WIDGET_COMMS_HUB = widgets.createWidget({
    type     = "html",
    name     = "lotj-comms",
    title    = "LOTJ Comms Hub",
    position = { x = commsHubX, y = commsHubY },
    size     = { width = 360, height = 420 },
    zIndex   = 15,
    visible  = false,
    appearance = padSkin.appearance,
  })
  -- QA-05 (live 2026-12-03): a pad the dock opens first shows inside the
  -- window, under the top bar and clear of the command bar with its own key
  -- (deckRules.padPlace); later opens keep where the player moved it.
  local function placePad(id, width, height)
    if padHost and padHost.has(id) then return {} end -- the deck page places its pads
    local win = getWindowSize()
    local inset = deckRules.inset(win.width, loadTable and loadTable("lotj-layout") or nil)
    local spot = deckRules.padPlace(win, { width = width, height = height }, inset)
    resizeWidget(id, spot.width, spot.height)
    moveWidget(id, spot.x, spot.y)
    return spot
  end
  local commsPlaced = false
  local function showComms()
    if not WIDGET_COMMS_HUB then return end
    if not commsPlaced then commsPlaced = placePad(WIDGET_COMMS_HUB, 360, 420) ~= nil end
    widgets.showWidget(WIDGET_COMMS_HUB, true)
  end
  -- The CM key (and COMMS on the launcher) is a toggle: a second press closes it.
  local function toggleComms()
    if WIDGET_COMMS_HUB and widgets.getWidgetProperty(WIDGET_COMMS_HUB, "visible") == true then
      widgets.hideWidget(WIDGET_COMMS_HUB)
    else
      showComms()
    end
  end

  -- Ship HUD (HTML)
  WIDGET_SHIP_HUD = createWidget({
    type     = "html",
    name     = "lotj-ship-hud",
    title    = "🛡️ SHIP STATUS",
    position = { x = shipHudX, y = shipHudY },
    size     = { width = 320, height = 220 },
    zIndex   = 18,
    visible  = false,
  })

  -- Space Radar (Canvas)
  WIDGET_SPACE_RADAR = createWidget({
    type     = "canvas",
    name     = "lotj-space-radar",
    title    = "🚀 TACTICAL RADAR",
    position = { x = radarX, y = radarY },
    size     = { width = 180, height = 180 },
    zIndex   = 18,
    visible  = false,
  })

  -- Event feed (HUD-02): a frameless, see-through overlay near the top of the
  -- terminal, away from the command line (it showed as a titled window over it).
  WIDGET_EVENT_FEED = createWidget({
    type        = "html",
    name        = "lotj-event-feed",
    title       = "LOTJ Event Feed",
    position    = { x = statusBarX + 20, y = 48 },
    size        = { width = 320, height = 140 },
    zIndex      = 21,
    transparent = true,
    appearance  = { showTitleBar = false, autoHideSettingsCog = true, borderWidth = 0, backgroundOpacity = 0 },
  })

  -- Opponent panel (HUD-04): shown while Char.Enemy names an opponent.
  WIDGET_OPPONENT = createWidget({
    type     = "html",
    name     = "lotj-opponent",
    title    = "LOTJ Opponent",
    position = { x = statusBarX + 330, y = math.max(0, statusBarY - 150) },
    size     = { width = 220, height = 110 },
    zIndex   = 21,
    visible  = false,
  })

  -- Console windows (UI-02): frameless widgets drawn by the UI kit; [_] docks them.
  local dock = windowDock.create({
    kit = uiKit, font = uiFont,
    position = { x = statusBarX + 340, y = statusBarY },
  })
  local aurebesh = settings.get("aurebesh")
  local datapad = datapadWidget.create({
    kit = padKit, font = uiFont, dock = dock, aurebesh = aurebesh,
    position = { x = datapadX, y = datapadY },
    newApp = function(publish)
      return datapadApplication.new({ rules = datapadRules, send = sendGameCommand, publish = publish })
    end,
  })
  WIDGET_DATAPAD = datapad and datapad.id
  -- Station consoles (UI-03): every catalog command on a key, the palette and the Holocron.
  local console = consoleWidget.create({
    kit = padKit, font = uiFont, dock = dock, aurebesh = aurebesh,
    position = { x = datapadX + 20, y = datapadY + 20 },
    openDatapad = datapad and function()
      dock.remove(datapad.id)
      datapad.show()
    end,
    newApp = function(publish)
      return consoleApplication.new({ catalog = consoleCatalog, rules = commandForm, send = sendGameCommand, publish = publish, t = i18n.t,
        gates = function(id, keys) return flightGates.gates(id, keys, shipState) end })
    end,
    newLive = function(publish)
      return liveApplication.new({ rules = liveRules, publish = publish })
    end,
  })
  liveReadout = console and console.live
  stationConsole = console
  -- ONB-03: help topics by category; links open the official help page.
  local holocron = holocronWidget.create({
    kit = padKit, font = uiFont, dock = dock, aurebesh = aurebesh,
    position = { x = datapadX + 40, y = datapadY + 40 },
    newApp = function(publish)
      return holocronApplication.new({ catalog = holocronCatalog, rules = holocronRules, send = sendGameCommand,
        publish = publish,
        link = function(label, url)
          if hyperlink then hyperlink("$C[HOLOCRON] " .. label .. "$n", url, { hint = "Opens the official help in the browser" }) end
        end })
    end,
  })
  -- Own terminal: the game lines with their colours, ids for retraction and
  -- the command history; the deck mounts it as its centre panel and owns the
  -- command slot and MudForge's terminal (src/adapters/ui/lotj-terminal.lua).
  local terminalRules = loadModule("src/domain/terminal-buffer.lua")
  local ownTerminalApplication = loadModule("src/application/terminal.lua")
  local terminalComponent = loadModule("src/adapters/ui/lotj-terminal.lua")
  local holocast = loadModule("src/adapters/ui/lotj-holocast.lua")
  local gameTip = loadModule("src/domain/game-tip.lua")
  local commandOutcome = loadModule("src/domain/command-outcome.lua")
  local roomRules = loadModule("src/domain/room.lua")
  ownTerminal = terminalComponent.create({
    -- I18N-04: the page's translation answers and translator states.
    translated = function(data) events.ptAnswer(data) end,
    trState = function(state)
      ownTerminal.app.note(i18n.t("tr.state." .. tostring(state), nil, "Translator: " .. tostring(state)))
    end,
    newApp = function(publish)
      return ownTerminalApplication.new({ rules = terminalRules, publish = publish,
        -- Nothing typed is echoed before the game logs the player in (GMCP
        -- Char.Info / Char.Vitals): the login answers include the password.
        echo = function() return loggedIn end,
        schedule = function(milliseconds, callback)
          local timer = addTimer(milliseconds, callback)
          return timer ~= nil and timer ~= ""
        end,
        -- As if typed: aliases, ";" stacking and the plugins' own commands.
        run = function(command)
          if events.ptSpeech(command) then return end
          (executeCommand or send)(events.ptCommand(command) or command)
        end,
        -- DECK-29: each command's answer until its prompt, for its colour and hover.
        outcome = commandOutcome, isPrompt = roomRules.isPromptLine,
        -- DECK-28: lotj-set ui_responses on shows every key command's answer.
        verbose = function() return settings.get("ui_responses") end, t = i18n.t })
    end,
  })
  -- I18N-04: in pt-BR, free text (say, tell, ooc...) goes to the game in English,
  -- translated on the device by the RP LOG page; game lines show in Portuguese.
  -- (one local for the module and its use case: init is at Lua 5.4's 200-local limit)
  local speech = loadModule("src/application/speech-translation.lua")
  local gamePhrases = loadModule("src/domain/game-phrases.lua")
  local protectedTerms = loadModule("src/domain/protected-terms.lua")
  speech = speech.new({
    speech = ptWords.speech, ask = ownTerminal.ask, send = send, note = ownTerminal.app.note, t = i18n.t,
    schedule = function(milliseconds, callback) addTimer(milliseconds, callback) end })
  events.ptSpeech = function(command) return i18n.locale() == "pt-BR" and speech.take(command) end
  events.ptAnswer = speech.answer
  -- lotj-translate <line>: the translation of a free-text line, noted in the RP LOG, never sent.
  registerCommand("lotj-translate", function(args)
    if type(args) == "table" then args = table.concat(args, " ") end
    if not speech.dry(args) then print("LOTJ " .. i18n.t("tr.dry.usage")) end
  end, i18n.t("cmd.lotj-translate"))
  events.ptTranslating = function()
    ownTerminal.translating(i18n.locale() == "pt-BR", gamePhrases, protectedTerms, settings.get("offline_translator"))
  end
  events.ptTranslating()
  settings.onChange("offline_translator", events.ptTranslating)
  -- QA-07 host port: the DEV harness and specs mount the component until the deck does.
  if host.mountTerminal then host.mountTerminal(ownTerminal) end
  -- ROOM-01: room panel fed by Room.Info and the FND-05 line classifier.
  local gameLineRules = loadModule("src/domain/game-line.lua")
  local roomStatus = loadModule("src/domain/room-status.lua")
  local roomApplication = loadModule("src/application/room-panel.lua")
  local roomWidget = loadModule("src/adapters/ui/lotj-room-panel.lua")
  local gameLine = gameLineRules.new({ chat = chatParser, flight = flightEvents, radar = radarScan,
    combat = combatLine })
  roomPanel = roomWidget.create({
    kit = uiKit, font = uiFont, dock = dock, aurebesh = aurebesh,
    position = { x = commsHubX, y = math.max(20, commsHubY - 320) },
    newApp = function(publish, shown)
      -- The description leaves the terminal while a room card shows it (panel or deck).
      local function gag() return settings.get("room_panel_gag") and (deckApp ~= nil or shown()) end
      return roomApplication.new({ rules = roomRules, status = roomStatus, classify = gameLine.classify,
        publish = function(snapshot)
          publish(snapshot)
          if gameState then gameState.roomFlags(snapshot.flags) end
          if deckApp then deckApp.room(snapshot) end
        end,
        send = sendGameCommand, gag = gag, prefill = deckLink.prefill,
        retract = ownTerminal.app.retract })
    end,
  })
  -- ONB-01: guided tutorial; progress per world in the lotj-tutorial table.
  local windows = {
    console = console and function() console.show() end,
    datapad = datapad and function()
      dock.remove(datapad.id)
      datapad.show()
    end,
    holocron = holocron and function() holocron.open() end,
  }
  local tutorial = tutorialWidget.create({
    kit = padKit, font = uiFont, dock = dock, aurebesh = aurebesh,
    position = { x = datapadX + 100, y = datapadY + 20 },
    newApp = function(view)
      local ports = {
        rules = tutorialRules, publish = view.publish, show = view.show, hide = view.hide,
        load = function() return loadTable and loadTable("lotj-tutorial") end,
        save = function(progress) return saveTable and saveTable("lotj-tutorial", progress) end,
        send = sendGameCommand,
        prefill = deckLink.prefill,
        holocron = function(topic) if holocron then holocron.open(topic) end end,
        open = function(target) if windows[target] then windows[target]() end end,
        t = i18n.t,
      }
      return tutorialApplication.new(ports)
    end,
  })
  -- UI-12: the SETTINGS pad; the SET launcher key and `lotj-settings` open it.
  local settingsPad = settingsPadWidget.create({
    kit = padKit, font = uiFont, dock = dock, aurebesh = aurebesh,
    position = { x = datapadX + 140, y = datapadY + 10 },
    newApp = function(view)
      return settingsPadApplication.new({ settings = settings, rules = settingsRules, t = i18n.t,
        publish = view.publish, show = view.show, colors = colors, colorRules = colorRules,
        chatTabs = chatTabs, chatTabRules = chatTabRules,
        themeVars = function() return deckThemes.get(deckThemes.id(padConsole.id) or "neutral").vars end })
    end,
  })
  -- The tutorial never opens by itself: the GUIDE launcher key and `lotj-tutorial` open it.
  settings.onChange("aurebesh", function(on)
    if datapad then datapad.script(on) end
    if console then console.script(on) end
    if holocron then holocron.script(on) end
    if roomPanel then roomPanel.script(on) end
    if tutorial then tutorial.script(on) end
    if settingsPad then settingsPad.script(on) end
  end)

  -- Set initial active widget for canvas drawing
  setActiveWidget(WIDGET_SPACE_RADAR)

  -- Initialize sub-widgets with widget IDs
  -- I18N-02: the pages the kit does not build get the strings with localize
  -- and follow language changes.
  statusBar.init(WIDGET_STATUS_BAR, { vitals = vitalsHud, ship = shipHud }, consoleSkin, uiKit.localize)
  -- follow(id): a pad is relabelled through the pad host.
  local function follow(id)
    if padHost and padHost.has(id) then
      uiKit.follow(function(message) widgets.sendWidgetMessage(id, message) end)
    else
      uiKit.follow(id)
    end
  end
  for _, id in ipairs({ WIDGET_STATUS_BAR, WIDGET_EVENT_FEED, WIDGET_OPPONENT, WIDGET_COMMS_HUB }) do follow(id) end
  commsWidget.init(WIDGET_COMMS_HUB, padSkin, uiKit.scroll, uiKit.localize, widgets)
  commsHub, chatLine = commsWidget, chatParser
  -- HUD-02: effects instead of more terminal text; the button collapses MudForge's terminal.
  eventFeed = eventFeedApplication.new({
    rules = eventFeedRules, combat = combatLine.classify, flight = flightEvents.classify,
    publish = eventFeedWidget.publish,
    now = function() return math.floor(os.clock() * 1000) end,
    t = i18n.t,
    terminal = {
      hide = function() return hideWidget("terminal", true) end,
      show = function() return showWidget("terminal", true) end,
    },
  })
  eventFeedWidget.init(WIDGET_EVENT_FEED, { ready = eventFeed.refresh, toggleTerminal = eventFeed.toggleTerminal,
    localize = uiKit.localize })
  opponentPanel = opponentApplication.new({
    enemy = vitalsHud.enemy, rules = opponentRules, publish = opponentWidget.publish, send = sendGameCommand,
    show = function() if WIDGET_OPPONENT then showWidget(WIDGET_OPPONENT) end end,
    hide = function() if WIDGET_OPPONENT then hideWidget(WIDGET_OPPONENT) end end,
  })
  opponentWidget.init(WIDGET_OPPONENT, opponentRules.ACTIONS, { ready = opponentPanel.refresh, action = opponentPanel.action,
    localize = uiKit.localize })
  registerCommand("lotj-feed", function(args)
    for _, line in ipairs(eventFeed.command(args)) do print("LOTJ " .. line) end
  end, i18n.t("cmd.lotj-feed"))
  -- COMMS-02: one per-world table keyed by Char.Info.name, shown on the hub's Comlinks tab.
  comlinks = comlinkApplication.new({ t = i18n.t,
    rules = comlinkRules,
    load = function() return loadTable and loadTable("lotj-comlinks") end,
    save = function(all) return saveTable and saveTable("lotj-comlinks", all) == true end,
    publish = commsWidget.handleComlinks,
  })
  registerCommand("comlinks", function(args)
    for _, line in ipairs(comlinks.command(args)) do print("LOTJ comlinks · " .. line) end
  end, i18n.t("cmd.comlinks"))
  -- HUD-03: upstream combatstats, shown in the comms hub Stats tab.
  combatStats = combatStatsApplication.new({ t = i18n.t,
    rules = combatStatsRules, classify = combatLine.classify, publish = commsWidget.handleCombatStats,
  })
  registerCommand("combatstats", function(args)
    for _, line in ipairs(combatStats.command(args)) do print("LOTJ " .. line) end
  end, i18n.t("cmd.combatstats"))
  local navigation = cockpitWidget.create({
    skin = padSkin,
    publicGalaxy = publicGalaxy,
    openMap = groundMap.open,
    openComms = showComms,
    place = placePad, widgets = widgets,
    t = i18n.t, localize = uiKit.localize,
  })
  if navigation then
    follow(navigation.id)
    targetCockpit = targetApplication.new({
      targetLock = targetLock,
      send = sendGameCommand,
      publish = function(state)
        navigation.publishTarget(state)
        if deckApp then deckApp.target(state) end
      end,
    })
    scrapperCockpit = cockpitApplication.new({
      shipPosition = shipPosition,
      radarScan = radarScan,
      publish = function(position, contacts, scanState, radarBusy)
        navigation.publish(position, contacts, scanState, radarBusy)
        targetCockpit.onRadar(position, contacts)
        if deckApp then deckApp.radar(position, contacts) end
      end,
      publishSystem = navigation.publishSystem,
      scan = sendGameCommand,
      schedule = scheduleNavigationReadout,
    })
    flightStatus = flightApplication.new({
      events = flightEvents,
      setting = settings.get,
      scan = function() scrapperCockpit.requestScan("radar") end,
      send = sendGameCommand,
      schedule = function(milliseconds, callback)
        local timer = addTimer(milliseconds, callback)
        if not timer or timer == "" then return nil end
        return function() removeTimer(timer) end
      end,
      publish = function(state)
        navigation.publishFlight(state)
        if deckApp then deckApp.flight(state) end
      end,
      tab = navigation.publishTab,
    })
    -- GAL-02/03: Galaxy.Systems map with calculate/showplanet menus.
    galaxyMap = galaxyApplication.new({ t = i18n.t,
      rules = galaxyRules, public = publicGalaxy, send = sendGameCommand,
      publishSystems = navigation.publishSystems, publishPlanet = navigation.publishPlanet,
      -- GAL-01: local markers, saved per world like the settings.
      markers = galaxyMarkers,
      load = function() return loadTable and loadTable("lotj-galaxy-markers") end,
      save = function(list) return saveTable and saveTable("lotj-galaxy-markers", list) == true end,
    })
    registerCommand("gmap", function(args)
      for _, line in ipairs(galaxyMap.gmap(args)) do print("LOTJ gmap · " .. line) end
    end, i18n.t("cmd.gmap"))
    navigation.publishSystems(galaxyMap.systems())
    navigation.bind(scrapperCockpit, targetCockpit, flightStatus, galaxyMap)
  end
  -- Launcher: one key per interface; windows open only from here or lotj-* commands.
  local function undock(window)
    return window and function()
      dock.remove(window.id)
      window.show()
    end
  end
  -- QA-05 (live 2026-12-03): a pad's dock key is a toggle, like CM's: a second press closes it.
  local function toggle(window, open)
    return window and open and function()
      if widgets.getWidgetProperty(window.id, "visible") == true then widgets.hideWidget(window.id) else open() end
    end
  end
  local openHolocron = holocron and function() holocron.open() end
  -- HOLOMAP: our own map window; the starter map merges on the map's first
  -- load. Room.Info reaches it through the ground map's listener (below) and
  -- a click walks through the ground mapper.
  local holomapRules = loadModule("src/domain/holomap.lua")
  local starterMap = loadModule("src/domain/starter-map.lua")
  local holomapApplication = loadModule("src/application/holomap.lua")
  local holomapWidget = loadModule("src/adapters/ui/lotj-holomap.lua")
  local uiGraphics = loadModule("src/adapters/ui/lotj-graphics.lua")
  local holomap = holomapWidget.create({
    kit = padKit, font = uiFont, dock = dock, aurebesh = aurebesh, legend = holomapRules.LEGEND, graphics = uiGraphics,
    position = { x = datapadX + 60, y = datapadY },
    native = groundMap.open,
    newApp = function(map, publish)
      local holomapPorts = { rules = holomapRules, starter = starterMap, map = map,
        publish = function(view)
          publish(view)
          if deckApp then deckApp.map(view) end
        end,
        walk = function(vnum) return groundMapper ~= nil and groundMapper.click(vnum) end,
        report = function(text) print("LOTJ map · " .. text) end }
      return holomapApplication.new(holomapPorts)
    end,
  })
  local launcher = launcherWidget.create({
    kit = uiKit, font = uiFont, aurebesh = aurebesh,
    position = { x = statusBarX, y = math.max(0, statusBarY - 92) },
    keys = {
      -- Labels and tooltips: launcher.<id> in src/domain/locale-*.lua.
      { id = "nav", color = "amber", open = navigation and navigation.show },
      { id = "map", color = "blue", open = holomap and holomap.open or groundMap.open },
      { id = "room", color = "green", open = roomPanel and roomPanel.show },
      { id = "comms", color = "blue", open = WIDGET_COMMS_HUB and toggleComms },
      { id = "console", color = "amber", open = toggle(console, undock(console)) },
      { id = "datapad", color = "green", open = toggle(datapad, undock(datapad)) },
      { id = "holocron", color = "blue", open = toggle(holocron, openHolocron) },
      { id = "guide", color = "white", open = tutorial and tutorial.open },
      { id = "settings", color = "white", open = settingsPad and settingsPad.open },
    },
  })
  if holomap then
    settings.onChange("aurebesh", function(on) holomap.script(on) end)
  end
  if launcher then
    settings.onChange("aurebesh", function(on) launcher.script(on) end)
  end
  -- DECK-2: the action requirements over the known game state. Facts come
  -- from GMCP and from read-only status commands sent only at login and on
  -- lotj-refresh (docs/lotj-questions.md #1); the answers stay off the RP LOG.
  local requirementRules = loadModule("src/domain/requirements.lua")
  local requirementData = loadModule("src/domain/action-requirements.lua")
  local gameStateApplication = loadModule("src/application/game-state.lua")
  local statusOutput = loadModule("src/adapters/text/status-output.lua")
  local requirements = requirementRules.new(requirementData)
  gameState = gameStateApplication.new({
    ship = flightGates.ship,
    parsers = statusOutput,
    needed = requirements.needed,
    load = function() return loadTable and loadTable("lotj-game-state") end,
    save = function(data) return saveTable ~= nil and saveTable("lotj-game-state", data) == true end,
    send = sendGameCommand,
    schedule = function(milliseconds, callback)
      local timer = addTimer(milliseconds, callback)
      if not timer or timer == "" then return nil end
      return function() removeTimer(timer) end
    end,
    changed = function() if deckApp then deckApp.refresh() end end,
  })
  local function allowed(id) return (requirements.allowed(id, gameState.facts())) end
  registerCommand("lotj-refresh", function()
    gameState.refresh()
    print(i18n.t("out.refresh"))
  end, i18n.t("cmd.lotj-refresh"))

  -- The fixed deck (base UI, FIG-03 full screen): one locked widget over the
  -- window. Items and places (navigation, comms, datapad, systems) open
  -- their own floating windows from it.
  local characterPanel -- CHARACTER panel (src/application/character.lua), made with the deck
  local hailPanel -- HAIL screen (src/application/hail.lua, ROOM-06), made with the deck
  local automationPanel -- AUTO panel (src/application/automation.lua), made with the bot
  if settings.get("deck") then
    local opens = {
      nav = navigation and navigation.show,
      comms = WIDGET_COMMS_HUB and toggleComms,
      datapad = toggle(datapad, undock(datapad)),
      systems = toggle(console, undock(console)),
      map = holomap and toggle(holomap, holomap.open) or groundMap.open,
      help = toggle(holocron, openHolocron),
      settings = toggle(settingsPad, settingsPad and settingsPad.open),
    }
    -- lotj-layout: the inset above MudForge's bottom bar and full | parts, saved per world.
    local layoutSaved = loadTable and loadTable("lotj-layout") or {}
    local function saveLayout(changes)
      for key, value in pairs(changes) do layoutSaved[key] = value end
      if saveTable then saveTable("lotj-layout", layoutSaved) end
    end
    local applyLayout -- set once the deck exists (the parts' FULL DECK key calls it)
    -- Deck theme: neutral or a clan console, saved per world with the layout.
    -- CHARACTER panel: inventory, equipment, stats and who without typing.
    local characterOutput = loadModule("src/adapters/text/character-output.lua")
    local characterApplication = loadModule("src/application/character.lua")
    local itemKinds = loadModule("src/domain/item-kind.lua")
    -- A panel's command runs as if typed (the RP LOG echoes it); false while offline.
    local function gameSend(command)
      local session = getSession()
      if not session or not session.connected then return false end
      ownTerminal.app.submit(command, "ui")
      return true
    end
    characterPanel = characterApplication.new({ rules = characterOutput, t = i18n.t,
      kinds = itemKinds, -- UI-10: icon and colour per item
      send = gameSend,
      prefill = function(text) if deckApp then deckApp.prefill(text) end end,
      whisper = function(name) return deckApp ~= nil and deckApp.whisper(name) end,
      publish = function(view)
        dataBacklog.character(view)
        if deckApp then deckApp.character(view) end
      end,
      isPrompt = roomRules.isPromptLine,
      schedule = function(milliseconds, callback)
        local timer = addTimer(milliseconds, callback)
        if not timer or timer == "" then return nil end
        return function() removeTimer(timer) end
      end,
    })
    -- HAIL screen: a bare hail lists the destinations in their own window.
    local hailRules = loadModule("src/domain/hail.lua")
    local hailApplication = loadModule("src/application/hail.lua")
    hailPanel = hailApplication.new({ rules = hailRules,
      send = gameSend,
      publish = function(view) if deckApp then deckApp.hail(view) end end,
      isPrompt = roomRules.isPromptLine,
      schedule = function(milliseconds, callback)
        local timer = addTimer(milliseconds, callback)
        if not timer or timer == "" then return nil end
        return function() removeTimer(timer) end
      end,
    })
    -- ROOM-07: the commands a room's text suggests, among the game's own verbs.
    local roomHints = loadModule("src/domain/room-hints.lua")
    local commandWords = loadModule("src/domain/command-words.lua")
    local deck
    local deckClan -- the character's clan (GMCP Char.Info), for the theme menu's suggestion
    events.subscribe("gmcp:Char.Info", function(data)
      local name = type(data) == "table" and (data.clan or data.clanName) or nil
      if type(name) == "string" and name ~= deckClan then
        deckClan = name
        if deck then deck.theme(layoutSaved.theme or "neutral") end
      end
    end)
    -- UI-19: on a phone, once per world, where to hide MudForge's Quick Actions row.
    local quickActionsTipApplication = loadModule("src/application/quick-actions-tip.lua")
    local quickActionsTip = quickActionsTipApplication.new({
      narrow = deckRules.NARROW,
      width = function() local size = getWindowSize(); return type(size) == "table" and size.width or nil end,
      seen = function() return layoutSaved.quickActionsTip == true end,
      markSeen = function() saveLayout({ quickActionsTip = true }) end,
      note = print,
      showLog = function() if deckApp then deckApp.pane("center") end end,
      popup = function(text) if deckApp then deckApp.tip(text) end end,
      t = i18n.t,
    })
    local function chooseTheme(name)
      local id = deckThemes.id(name)
      if not id then return false end
      saveLayout({ theme = id })
      padConsole.id = id
      if deck then deck.theme(id) end
      for _, made in ipairs(pads) do if made then made.post({ event = "theme", vars = deckThemes.get(id).pad }) end end
      if padSkin.retheme then
        padSkin.retheme(deckThemes.get(id).pad)
        commsWidget.reskin(padSkin)
        if navigation then navigation.reskin(padSkin) end
      end
      quickActionsTip.themeChosen()
      return true
    end
    deck = deckWidget.create({
      themes = colorThemes,
      theme = function() return layoutSaved.theme or "neutral" end,
      clan = function() return deckClan end,
      onTheme = chooseTheme,
      kit = uiKit, font = uiFont, aurebesh = aurebesh, size = getWindowSize,
      graphics = uiGraphics, pads = padHost,
      -- SHIP-02: the canopy over the RP LOG in the pilot seat, with its painted frames (ART-01).
      cockpit = { markup = cockpitUi.markup, css = cockpitUi.css .. canopyArt.css, script = cockpitUi.script },
      layout = function() return layoutSaved.layout end,
      narrow = deckRules.NARROW, shortcuts = deckRules.SHORTCUTS,
      inset = function(width) return deckRules.inset(width or getWindowSize().width, layoutSaved) end,
      onLayout = function(mode) if applyLayout then applyLayout(mode) end end,
      -- The RP LOG is the own terminal (the QA-07 harness mounts it instead when present).
      terminal = not host.mountTerminal and ownTerminal or nil,
      holocast = holocast, -- COMMS-04: broadcasts as holo projections
      newApp = function(publish)
        return deckApplication.new({ rules = deckRules, cockpit = cockpitRules, publish = publish, character = characterPanel, t = i18n.t,
          chatTabs = chatTabs, chatTabRules = chatTabRules, -- UI-12: the player's RP LOG tabs
          -- UI-01: the narrow deck's pane, kept per world (per character) with the layout.
          pane = function() return layoutSaved.pane end,
          savePane = function(id) saveLayout({ pane = id }) end,
          -- A key's command runs as if typed (aliases) and the RP LOG echoes it
          -- (DECK-28: silent ones next to each other share one line).
          send = function(command)
            local session = getSession()
            if not session or not session.connected then return false end
            ownTerminal.app.submit(command, "ui")
            return true
          end,
          open = function(name)
            if not opens[name] then return false end
            opens[name]()
            return true
          end,
          walk = holomap and function(vnum) holomap.app.click(vnum) end,
          floor = holomap and function(z) holomap.app.floor(z) end,
          recenter = holomap and function() holomap.app.recenter() end,
          allowed = allowed,
          autoOp = function(op, a) return automationPanel ~= nil and automationPanel.op(op, a) end,
          hints = function(lines) return roomHints.find(lines, commandWords) end,
          hailOp = function(op, a)
            if op == "open" then return hailPanel.open() end
            if op == "go" then return hailPanel.go(a) end
            if op == "close" then hailPanel.close(); return true end
            return false
          end,
          position = function() return gameState.facts().position end,
          -- DECK-27: the skills bar from the learned skills (`practice`).
          skillBar = skillBarRules.new(skillBarData), skills = function() return gameState.facts().skills end,
          me = function() return deckLink.me end,
          entity = function(choice) return roomPanel ~= nil and roomPanel.app.menu(choice) end,
          isPrompt = roomRules.isPromptLine,
          schedule = function(milliseconds, callback)
            local timer = addTimer(milliseconds, callback)
            if not timer or timer == "" then return nil end
            return function() removeTimer(timer) end
          end })
      end,
    })
    if deck then
      deckApp = deck.app
      padDeck = deck
      -- I18N-02: the view's labels come from Lua; a new language sends it again.
      language.onChange(function()
        if characterPanel then deck.app.character(characterPanel.view()) end
        if automationPanel then automationPanel.refresh() end
        deck.app.relabel()
        deck.theme(layoutSaved.theme or "neutral")
      end)
      deckLink.shown = function() return deck.layout() ~= "off" end
      -- UI-12: a new key or text colour repaints the deck at once.
      colors.onChange(function() deck.theme(layoutSaved.theme or "neutral") end)
      -- UI-13: the reading aid softens the deck's text colours.
      settings.onChange("reading_aid", function() deck.theme(layoutSaved.theme or "neutral") end)
      -- UI-12: the player's chat tabs redraw the RP LOG tabs at once.
      chatTabs.onChange(function() deck.app.tabs() end)
      settings.onChange("aurebesh", function(on) deck.script(on) end)
      -- What the deck replaces: MudForge's own widgets and our earlier base ones.
      -- Item and place windows (datapad, console, Holocron, tutorial, comms,
      -- navigation, holomap) start closed: MudForge restores the last
      -- session's open windows, and they then covered the deck. The dock
      -- keys and their commands open them again.
      -- MudForge's own widgets give way to the full deck; with the parts the
      -- player arranges everything, theirs included.
      local function builtIns(full)
        for _, builtIn in ipairs(deck.BUILT_IN) do
          if full then hideWidget(builtIn) elseif showWidget then showWidget(builtIn, true) end
        end
      end
      if hideWidget then
        if deck.layout() == "full" then builtIns(true) end
        local own = { WIDGET_STATUS_BAR, WIDGET_EVENT_FEED, WIDGET_COMMS_HUB }
        for _, window in pairs({ roomPanel, launcher, datapad, console, holocron, tutorial, settingsPad, navigation, holomap }) do
          own[#own + 1] = window.id
        end
        for _, id in pairs(own) do widgets.hideWidget(id) end
      end
      -- MudForge's top and bottom bars take part of getWindowSize() and no call
      -- reports the area left for widgets (docs/mudforge-questions.md 2.6):
      -- the deck stops deckRules.inset px above the window's bottom edge, more on
      -- a phone (lotj-layout inset <px>, saved per world for the window's kind).
      local function fitDeck(width, height)
        deck.fit(width, math.max(200, height - deckRules.inset(width, layoutSaved)))
      end
      local start = getWindowSize()
      fitDeck(start.width, start.height)
      local deckIcon
      if on then on("windowResize", function(event)
        fitDeck(event.width, event.height)
        -- Live 2026-12-06: a window that shrank to a phone left the ◈ DECK key off the screen.
        if deckIcon then moveWidget(deckIcon.id, math.max(0, event.width - 170), 56) end
      end) end
      -- applyLayout(mode): full deck or parts, saved; MudForge's widgets follow.
      -- The ◈ DECK key: a small floating window shown while the deck is off.
      deckIcon = padKit.window({
        name = "lotj-deck-icon", title = "LOTJ Deck", label = "DECK", native = true,
        -- No ✕ (it covered the key), and the key starts below MudForge's settings gear
        -- (24x24 at right-56, top+4, invisible until hover; mudforge-feedback 4.10).
        position = { x = math.max(0, start.width - 170), y = 56 }, size = { width = 92, height = 96 },
        zIndex = 40, visible = deck.layout() == "off", font = uiFont, aurebesh = aurebesh, close = false,
        css = ".deck-icon{border-radius:12px;padding:6px;padding-top:26px;gap:4px;align-items:center;justify-content:flex-start}"
          .. ".deck-icon .key{width:auto;min-width:64px}",
        body = '<div class="case deck-icon" data-grip><button class="key amber" type="button" id="deck-on" '
          .. 'title="Turn the LOTJ deck back on"><span class="lbl">◈ DECK</span>'
          .. '<span class="well"><span class="cap"></span></span></button></div>',
        script = '<script>document.getElementById("deck-on").addEventListener("click",function(){LotjUi.send("deck",{});});'
          .. 'LotjOnMessage(function(m){LotjUi.handle(m);});LotjUi.bindWindow();</script>',
        onMessage = function(event) if event == "deck" and applyLayout then applyLayout("full") end end,
      })
      local function showIcon(on)
        if not deckIcon then return end
        if on then showWidget(deckIcon.id, true) elseif hideWidget then hideWidget(deckIcon.id) end
      end
      showIcon(deck.layout() == "off")
      -- applyLayout(mode): full deck, parts, or off (MudForge's own layout and the ◈ DECK key), saved.
      applyLayout = function(word)
        if not deck.use(word) then return end
        saveLayout({ layout = word })
        if hideWidget then builtIns(word == "full") end
        showIcon(word == "off")
        print(i18n.t("out.layout." .. (word == "full" and "full" or word == "off" and "off" or "parts")))
      end
      registerCommand("lotj-deck-theme", function(args)
        local word = type(args) == "string" and args:match("^%s*(.-)%s*$") or ""
        if chooseTheme(word) then
          local key = deckThemes.id(word)
          print(i18n.t("out.deckTheme", { name = i18n.t("theme." .. key, nil, deckThemes.get(key).label) }))
        else
          local names = {}
          for _, entry in ipairs(deckThemes.list()) do names[#names + 1] = entry.id end
          print(i18n.t("out.deckTheme.usage", { names = table.concat(names, " | ") }))
        end
      end, i18n.t("cmd.lotj-deck-theme"))
      registerCommand("lotj-layout", function(args)
        local word = type(args) == "string" and args:match("^%s*(%S+)") or ""
        if word == "unlock" then
          deck.lock(false)
          print(i18n.t("out.layout.unlocked"))
        elseif word == "lock" or word == "reset" then
          deck.lock(true)
          local size = getWindowSize()
          fitDeck(size.width, size.height)
          print(i18n.t("out.layout.locked"))
        elseif word == "inset" and tonumber(args:match("^%s*%S+%s+(%-?%d+)")) then
          local size = getWindowSize()
          local inset = math.max(0, tonumber(args:match("^%s*%S+%s+(%-?%d+)")))
          saveLayout({ [deckRules.insetKey(size.width)] = inset })
          fitDeck(size.width, size.height)
          print(i18n.t(size.width < deckRules.NARROW and "out.layout.inset.narrow" or "out.layout.inset", { inset = inset }))
        elseif word == "full" or word == "parts" or word == "off" then
          applyLayout(word)
        else
          print(i18n.t("out.layout.usage", { inset = deckRules.inset(getWindowSize().width, layoutSaved), layout = deck.layout() }))
        end
      end, i18n.t("cmd.lotj-layout"))
      -- UI-01 · keyboard: MudForge keeps the keyboard in its own prompt (docs/mudforge-feedback.md
      -- 4.6), so the deck's panes, its THEME menu and its keys are plugin shortcuts too (addMacro),
      -- and command palette rows (Ctrl+K) with every console, all reachable without the mouse.
      local addPaletteCommand = host.addPaletteCommand or addPaletteCommand
      for _, shortcut in ipairs(deckRules.SHORTCUTS) do
        local function run() return deck.shortcut(shortcut.action, shortcut.arg) end
        local title = i18n.t("deck.shortcut." .. shortcut.id, nil, shortcut.title)
        if addMacro then addMacro(shortcut.key, run, { name = title, description = title }) end
        if addPaletteCommand then
          addPaletteCommand({ title = title, subtitle = shortcut.key, section = "LOTJ deck", run = run })
        end
      end
      if addPaletteCommand then
        for _, entry in ipairs(deckThemes.list(nil, i18n.t)) do
          addPaletteCommand({ title = i18n.t("deck.palette.theme", { name = entry.label }), subtitle = entry.lore, section = "LOTJ deck",
            id = "lotj-deck-theme-" .. entry.id, keywords = { "theme", "console", entry.id },
            run = function() chooseTheme(entry.id) end })
        end
      end
    end
  end
  -- ROOM-03: the automapper writes through the ground map's Mapper API port.
  local mapperRules = loadModule("src/domain/ground-mapper.lua")
  local mapperApplication = loadModule("src/application/ground-mapper.lua")
  groundMapper = mapperApplication.new({
    rules = mapperRules, classify = gameLine.classify, map = groundMap.port, setting = settings.get,
    report = function(text) print("LOTJ map · " .. text) end,
  })
  -- lotj-debug gmcp: what the game sent, per package (counts and the last packet).
  local gmcpLogRules = loadModule("src/domain/gmcp-log.lua")
  local gmcpLog = gmcpLogRules.new(function() return os.date("%H:%M:%S") end)
  -- The plugin's own Ship.Info (boarding, leaving: see below) is not the game's.
  local synthetic = false
  local function shipSignal(packet)
    synthetic = true
    events.publish("gmcp:Ship.Info", packet)
    synthetic = false
  end
  for _, package in ipairs({ "Char.Info", "Char.Vitals", "Char.Enemy", "Ship.Info" }) do
    events.subscribe("gmcp:" .. package, function(data) if not synthetic then gmcpLog.seen(package, data) end end)
  end
  groundMap.init(navigation and navigation.publishRoom, function(data)
    gmcpLog.seen("Room.Info", data)
    if galaxyMap then galaxyMap.observeRoom(data) end
    if roomPanel then roomPanel.observeRoom(data) end
    dataBacklog.room(data)
    if holomap then holomap.roomInfo(groundMapper.current()) end
  end, groundMapper, i18n.t("map.window"))

  -- UTIL-09 blank-line gag and UTIL-07 gradient commands.
  local terminalTools = terminalApplication.new({ t = i18n.t,
    gradient = gradientRules, send = sendGameCommand,
    paste = pasteRules, prefill = deckLink.prefill,
    addTrigger = addTrigger, enableTrigger = enableTrigger, disableTrigger = disableTrigger,
    setting = settings.get, onChange = settings.onChange,
  })
  if addTrigger and enableTrigger then terminalTools.install() end
  -- ONB-04: datanet, changes, mail and note lines reprinted in place as links
  -- (a trigger callback that returns false hides the line; hyperlink() takes its place).
  local gameLinks = linkApplication.new({
    rules = linkRules, setting = settings.get,
    show = textLinks.show({ hyperlink = hyperlink }),
  })
  textLinks.install({ addTrigger = addTrigger, hyperlink = hyperlink }, gameLinks.read)
  -- The deck's RP LOG shows the same lines from onLine: its own reader tags each row as a link.
  local deckLinks = linkApplication.new({ rules = linkRules, setting = settings.get, show = function() end })
  -- UTIL-08: one plugin file per day (per world), only while session_log is on.
  sessionLog = logApplication.new({ t = i18n.t,
    rules = logRules, setting = settings.get, date = os.date,
    append = pluginFile.appender(host.appendPluginFile or appendPluginFile),
  })
  -- lotj-debug room: what the room panel saw (last Room.Info, phase, counts),
  -- for a player to paste into a bug report.
  registerCommand("lotj-debug", function(args)
    local what = type(args) == "string" and args:match("^%s*(%S+)") or nil
    if what == "room" and roomPanel then
      for _, line in ipairs(roomPanel.app.debug()) do print("LOTJ debug · " .. line) end
    elseif what == "gmcp" then
      for _, line in ipairs(gmcpLog.lines()) do print("LOTJ debug · " .. line) end
    elseif what == "echo" then
      -- The RP LOG's last typed commands as Lua holds them (never a password:
      -- one typed after a password prompt is not echoed).
      for _, entry in ipairs(ownTerminal.app.echoed(10)) do
        print("LOTJ debug · echo #" .. entry.id .. (entry.sent and " sent " or " waiting ") .. entry.text)
      end
    else
      print("LOTJ debug · usage: lotj-debug room | gmcp | echo")
    end
  end, i18n.t("cmd.lotj-debug"))
  registerCommand("lotj-theme", function(args) lotjThemeCommand(args, i18n.t) end, i18n.t("cmd.lotj-theme"))
  registerCommand("lotj-log", function()
    for _, line in ipairs(sessionLog.status()) do print("LOTJ log · " .. line) end
  end, i18n.t("cmd.lotj-log"))
  local function printLines(lines)
    for _, line in ipairs(lines) do print("LOTJ " .. line) end
  end
  registerCommand("gradient", function(args) printLines(terminalTools.gradient(args, false)) end,
    i18n.t("cmd.gradient"))
  registerCommand("cgradient", function(args) printLines(terminalTools.gradient(args, true)) end,
    i18n.t("cmd.cgradient"))
  registerCommand("lotj-paste", function(args) printLines(terminalTools.paste(args)) end,
    i18n.t("cmd.lotj-paste"))

  -- ROOM-05 numpad movement and scan, COMMS-03 Alt+1..0 (addMacro, never addAlias).
  if addMacro then
    keyApplication.new({
      bindings = keyBindings, addMacro = addMacro, enableMacro = enableMacro, disableMacro = disableMacro,
      setting = settings.get, onChange = settings.onChange,
      selectTab = function(index)
        commsWidget.selectTab(index)
        focusPrompt()
      end,
    }).install()
  end

  -- Register theme on connect (also handled in onConnect for reconnects)
  registerLOTJTheme()

  -- Register event handlers
  registerWidgetEvents()

  -- FND-03: one onGMCPUpdate listener per package publishes "gmcp:<package>";
  -- each panel subscribes. Subscribers run in this order.
  local function observeLive(package, data)
    if liveReadout then liveReadout.observe(package, data) end
  end
  events.subscribe("gmcp:Char.Vitals", function(data)
    statusBar.onGMCPUpdateCharVitals(data)
    observeLive("Char.Vitals", data)
    if combatStats then combatStats.observeVitals(data) end
    if eventFeed then eventFeed.observeVitals(data) end
  end)
  events.subscribe("gmcp:Ship.Info", function(data)
    observeLive("Ship.Info", data)
    setShipState(flightGates.ship(data, shipState))
    if type(data) ~= "table" then data = nil end
    statusBar.onGMCPUpdateShipInfo(data)
    local session = getSession()
    if scrapperCockpit and session and session.connected then
      if data then
        scrapperCockpit.observe(data.posX, data.posY, data.posZ)
      else
        scrapperCockpit.observe()
      end
    end
  end)
  events.subscribe("gmcp:Ship.System", function(data)
    local session = getSession()
    if scrapperCockpit and session and session.connected then
      if type(data) == "table" then
        scrapperCockpit.observeSystem(data.x, data.y)
      else
        scrapperCockpit.observeSystem()
      end
    end
  end)
  events.subscribe("gmcp:Galaxy.Systems", function(data)
    if galaxyMap then galaxyMap.observe(data) end
  end)
  events.subscribe("gmcp:Char.Enemy", function(data)
    statusBar.onGMCPUpdateCharEnemy(data)
    if opponentPanel then opponentPanel.observe(data) end
    observeLive("Char.Enemy", data)
  end)
  events.subscribe("gmcp:Char.Info", function(data)
    observeLive("Char.Info", data)
    comlinks.observeInfo(data)
  end)
  events.subscribe("gmcp:Char.Chat", function(data)
    statusBar.onGMCPUpdateCharChat(data)
    if deckApp then deckApp.comm(data) end
  end)
  -- The deck keeps its own merged views (partial packets, as the status bar does).
  local deckVitals, deckShip
  events.subscribe("gmcp:Char.Vitals", function(data)
    if not deckApp then return end
    deckVitals = vitalsHud.merge(deckVitals, type(data) == "table" and data or nil)
    if deckVitals then deckApp.vitals(vitalsHud.view(deckVitals)) end
  end)
  events.subscribe("gmcp:Ship.Info", function(data)
    if not deckApp then return end
    deckShip = shipHud.merge(deckShip, type(data) == "table" and data or nil)
    deckApp.ship(shipState, shipHud.view(deckShip))
  end)
  events.subscribe("gmcp:Char.Enemy", function(data)
    if deckApp then deckApp.enemy(vitalsHud.enemy(data)) end
  end)
  -- PERF-02: one deck view per GMCP packet, not one per listener.
  gmcpBridge.install(onGMCPUpdate, events, nil, function(fn)
    if deckApp then deckApp.batch(fn) else fn() end
  end)

  -- Session hooks: onConnect/onDisconnect publish only for this session.
  events.subscribe("session:connected", function(sessionId)
    if gmcpSupport then gmcpSupport.connected(sessionId) end
    if eventFeed then eventFeed.connected() end
    if scrapperCockpit then scrapperCockpit.resetSession() end
    if targetCockpit then targetCockpit.reset() end
    if commsHub then commsHub.resetHistory() end
    if liveReadout then liveReadout.reset() end
    statusBar.reset()
    setShipState(nil)
    if deckApp then deckApp.ship(nil, nil) end
  end)
  events.subscribe("session:disconnected", function()
    if scrapperCockpit then scrapperCockpit.resetSession() end
    if targetCockpit then targetCockpit.reset() end
    if liveReadout then liveReadout.reset() end
    if flightStatus then flightStatus.reset() end
    if combatStats then combatStats.disconnected() end
    if eventFeed then eventFeed.disconnected() end
    if opponentPanel then opponentPanel.reset() end
    statusBar.reset()
    setShipState(nil)
    if gmcpSupport then gmcpSupport.disconnected() end
  end)

  -- Game lines: a subscriber returning false keeps the line off the terminal.
  -- Game state: GMCP facts, and the answers to its status probes (kept off the RP LOG).
  for _, package in ipairs({ "Ship.Info", "Char.Enemy", "Room.Info", "Char.Info" }) do
    events.subscribe("gmcp:" .. package, function(data)
      gameState.observe(package, data)
      if deckApp then deckApp.refresh() end
    end)
  end
  -- UTIL-01/02/03/06: lotj-bot automates only the skills HELP BOTTING allows, under
  -- the game's own `bot` command; its commands run as typed (echoed).
  local botRules = loadModule("src/domain/bot.lua")
  local botApplication = loadModule("src/application/bot.lua")
  local botLoop = botApplication.new({ rules = botRules, t = i18n.t,
    send = function(command)
      local session = getSession()
      if not session or not session.connected then return false end
      ownTerminal.app.submit(command)
      return true
    end,
    report = function(text) print("LOTJ bot · " .. text) end })
  registerCommand("lotj-bot", function(args)
    local word = type(args) == "string" and args:match("^%s*(%S+)") or ""
    if word == "stop" then botLoop.stop()
    elseif word == "continue" then botLoop.continue()
    elseif word == "status" then botLoop.status()
    else botLoop.start(args) end
  end, i18n.t("cmd.lotj-bot"))
  -- UTIL-04: lotj-repair. Not a bot skill (HELP BOTTING), so it runs only
  -- while the player is present: not AFK, no BOTTING flag (Char.Info.botting).
  local botFlag = false
  events.subscribe("gmcp:Char.Info", function(data)
    if type(data) == "table" and data.botting ~= nil then botFlag = data.botting == true end
  end)
  local function present() return not botLoop.afk() and not botFlag end
  local repairRules = loadModule("src/domain/autorepair.lua")
  local repairApplication = loadModule("src/application/autorepair.lua")
  local autorepair = repairApplication.new({ rules = repairRules, present = present, t = i18n.t,
    send = function(command)
      local session = getSession()
      if not session or not session.connected then return false end
      ownTerminal.app.submit(command)
      return true
    end,
    report = function(text) print(text) end,
    load = function() return loadTable and loadTable("lotj-repair") end,
    save = function(list) return saveTable ~= nil and saveTable("lotj-repair", list) == true end })
  registerCommand("lotj-repair", function(args) autorepair.command(args) end,
    i18n.t("cmd.lotj-repair"))
  events.subscribe("line", function(line) autorepair.line(line) end)
  -- NAV-11: lotj-fly, only while the player is present (flying is not a bot skill).
  local flightRules = loadModule("src/domain/autoflight.lua")
  local flightApplication = loadModule("src/application/autoflight.lua")
  local autoflight = flightApplication.new({ rules = flightRules, present = present, t = i18n.t,
    send = function(command)
      local session = getSession()
      if not session or not session.connected then return false end
      ownTerminal.app.submit(command)
      return true
    end,
    report = function(text) print(text) end,
    schedule = function(milliseconds, callback)
      local timer = addTimer(milliseconds, callback)
      if not timer or timer == "" then return nil end
      return function() removeTimer(timer) end
    end,
    load = function() return loadTable and loadTable("lotj-fly") end,
    save = function(config) return saveTable ~= nil and saveTable("lotj-fly", config) == true end })
  registerCommand("lotj-fly", function(args) autoflight.command(args) end,
    i18n.t("cmd.lotj-fly"))
  -- The planet lookup (showplanet) stays off the RP LOG.
  events.subscribe("line", function(line) if autoflight.line(line) then return false end end)
  -- UTIL-05: lotj-cargo trades along a route flown with lotj-fly, only while present.
  local cargoRules = loadModule("src/domain/autocargo.lua")
  local cargoApplication = loadModule("src/application/autocargo.lua")
  local autocargo = cargoApplication.new({ rules = cargoRules, present = present, t = i18n.t,
    flight = { fly = autoflight.fly, ship = autoflight.ship },
    send = function(command)
      local session = getSession()
      if not session or not session.connected then return false end
      ownTerminal.app.submit(command)
      return true
    end,
    report = function(text) print(text) end,
    load = function() return loadTable and loadTable("lotj-cargo") end,
    save = function(route) return saveTable ~= nil and saveTable("lotj-cargo", route) == true end })
  autoflight.onLanded(autocargo.landed)
  registerCommand("lotj-cargo", function(args) autocargo.command(args) end,
    i18n.t("cmd.lotj-cargo"))
  events.subscribe("line", function(line) autocargo.line(line) end)
  -- Prompt tokens (tone, time of day, ambience, OOC) for the top bar and the AUTO panel's DECK PROMPT.
  local promptInfo = loadModule("src/domain/prompt-info.lua")
  -- AUTO panel: the bot loops and the switches as deck keys.
  if deckApp then
    local automationApplication = loadModule("src/application/automation.lua")
    automationPanel = automationApplication.new({ bot = botLoop, settings = settings, t = i18n.t,
      list = settingsRules.list, prompt = promptInfo.DECK_PROMPT,
      prefill = function(text) deckApp.prefill(text) end,
      publish = function(view) deckApp.automation(view) end })
  end
  events.subscribe("line", function(line)
    botLoop.line(line)
    if automationPanel then automationPanel.poll() end
  end)
  -- A LotJ copyover can stop GMCP until a reconnect (live 2026-12-02,
  -- docs/lotj-questions.md #4): the RP LOG says what to do if the map freezes.
  events.subscribe("line", function(line)
    if type(line) == "string" and line:match("^%s*Copyover recovery complete%.") then
      print(i18n.t("out.copyover"))
    end
  end)
  -- Logged in once the game sends character GMCP; a new connection starts over.
  for _, package in ipairs({ "Char.Info", "Char.Vitals" }) do
    events.subscribe("gmcp:" .. package, function() loggedIn = true end)
  end
  events.subscribe("session:connected", function() loggedIn = false end)
  events.subscribe("gmcp:Char.Info", function(data)
    if type(data) == "table" and type(data.name) == "string" and data.name ~= "" then deckLink.me = data.name end
  end)
  events.subscribe("gmcp:Char.Info", function(data)
    if deckApp and type(data) == "table" and data.botting ~= nil then deckApp.botting(data.botting) end
  end)
  events.subscribe("session:disconnected", function() loggedIn = false end)
  -- LOOKING AT: the answer to a "look <name>" leaves the RP LOG for its panel.
  events.subscribe("send", function(text) if deckApp then deckApp.command(text) end end)
  events.subscribe("send", function(text) if hailPanel then hailPanel.command(text) end end)
  -- A bare look names a room the game sends no Room.Info for (live 2026-12-03).
  events.subscribe("send", function(text) if roomPanel then roomPanel.app.command(text) end end)
  events.subscribe("send", function(text) if gameState then gameState.command(text) end end)
  -- The flight update line ("Speed: 75  Fuel Level: 97%  Coords: x y z") is the
  -- ship's live position for the radar; with the deck on it leaves the RP LOG,
  -- which SHIP SYSTEMS already covers.
  events.subscribe("line", function(line)
    local readout = shipPosition.readout(line)
    if not readout then return end
    if scrapperCockpit then scrapperCockpit.observe(readout.x, readout.y, readout.z) end
    if deckApp then return false end
  end)
  -- LotJ sends no Ship.Info on boarding, leaving or landing: its lines stand in.
  events.subscribe("line", function(line)
    local packet = flightGates.signal(flightEvents.classify(line), shipState)
    if packet then shipSignal(packet) end
  end)
  -- A radar the player sends (deck key or typed) is read like the cockpit's own scan.
  events.subscribe("send", function(text)
    if scrapperCockpit and type(text) == "string" and text:lower():match("^%s*radar%s*$") then
      scrapperCockpit.requestScan("radar", true)
    end
  end)
  events.subscribe("line", function(line, _, raw)
    if deckApp and deckApp.lookLine(line, raw) then return false end
    if characterPanel and characterPanel.line(line) then return false end
    if hailPanel and hailPanel.line(line) then return false end
  end)
  -- The prompt's tone, time of day, ambience and OOC limit go to the top bar.
  events.subscribe("line", function(line)
    if deckApp and roomRules.isPromptLine(line) then deckApp.prompt(promptInfo.parse(line)) end
  end)
  events.subscribe("line", function(line)
    if not gameState.readLine(line) then return end
    if deckApp then deckApp.refresh() end
    return false
  end)
  events.subscribe("line", function(line, id, raw)
    local radarRow = scrapperCockpit and scrapperCockpit.readLine(line)
    if radarRow then dataBacklog.line(line) end
    if flightStatus then flightStatus.readLine(line) end
    if eventFeed then eventFeed.readLine(line) end
    if comlinks then comlinks.readLine(line) end
    if sessionLog then
      sessionLog.line(line)
      local warning = sessionLog.warning()
      if warning then print("LOTJ log · " .. warning) end
    end
    if combatStats then combatStats.readLine(line) end
    if commsHub and chatLine then
      local message = chatLine.read(line)
      if message then
        commsHub.handleChatMessage(message)
        if deckApp then deckApp.chat(message, id) end
      end
    end
    if groundMapper then groundMapper.readLine(line) end
    if deckApp then
      -- COMMS-05: a tip pops up over the RP LOG and stays in it.
      local tip = gameTip.read(line)
      if tip then deckApp.tip(tip, id) end
      local commands = deckLinks.commands(line)
      if commands then deckApp.link(id, commands) end
    end
    -- ROOM-01: a description line shown in the room panel leaves the terminal.
    if roomPanel and roomPanel.readLine(line, id, raw) then return false end
    -- What the deck already shows leaves the RP LOG: the prompt (top bar) and
    -- a radar's rows (CONTACTS). lotj-set deck_hide_known off keeps them.
    if deckApp and settings.get("deck_hide_known") and (radarRow or roomRules.isPromptLine(line)) then return false end
  end)
  -- ROOM-03: movement commands place the next mapped room (upstream pushMoveDir).
  events.subscribe("send", function(text)
    if groundMapper then groundMapper.sent(text) end
  end)

  -- Loaded mid-session (a reload, an update): onConnect will not fire for
  -- this connection, and the game sends GMCP only on a change, so MudForge's
  -- stored packets fill the screen now (vitals, room, ship, login state).
  local session = getSession()
  if session and session.connected then
    gmcpSupport.connected(session.id)
    gmcpBridge.replay(host.getGMCPData or getGMCPData, events, groundMap.roomInfo)
  end
end

-- ── Theme Registration ─────────────────────────────────────────
-- The client wears the LotJ console (FIG/UI-02 neutral console): warm-grey
-- hull chrome on the Forge chassis, green-phosphor CRT screens, amber accents,
-- and a phosphor terminal. Same id as before, so a world that already selected
-- it is restyled in place. From init/onConnect MudForge applies it only the
-- first time; `lotj-theme` (user-driven) always applies it.
local LOTJ_THEME = {
  id     = "lotj-holocron",
  name   = "LOTJ Console",
  colors = {
    background        = "80 12% 5%",
    foreground        = "92 70% 72%",
    card              = "45 6% 13%",
    cardForeground    = "92 70% 72%",
    popover           = "45 6% 13%",
    popoverForeground = "92 70% 72%",
    primary           = "92 72% 66%",
    primaryForeground = "90 45% 5%",
    secondary         = "45 7% 27%",
    secondaryForeground = "45 25% 88%",
    muted             = "45 6% 18%",
    mutedForeground   = "45 10% 62%",
    accent            = "33 100% 56%",
    accentForeground  = "30 45% 6%",
    destructive       = "4 100% 59%",
    destructiveForeground = "0 0% 98%",
    border            = "45 8% 30%",
    input             = "80 20% 8%",
    ring              = "92 72% 66%",
  },
  terminalBackground = "#070a05",
  terminalColors = {
    foreground = "#a8e86a", cursor = "#d8ffa8", selectionBackground = "#3f5a2a",
    black = "#0d140a", red = "#ff5a45", green = "#8ff06a", yellow = "#ffb13b",
    blue = "#5aa8ff", magenta = "#d58cff", cyan = "#5fe3d8", white = "#c8d8b8",
    brightBlack = "#5c6b52", brightRed = "#ff8a78", brightGreen = "#c8ff8a", brightYellow = "#ffd27a",
    brightBlue = "#8cc4ff", brightMagenta = "#e7b2ff", brightCyan = "#9ff3ea", brightWhite = "#f0ffe0",
  },
  skin = "forge",
}

registerLOTJTheme = function()
  local themeId = registerTheme(LOTJ_THEME)
  if themeId then
    setTheme(themeId)
  end
  return themeId
end

-- lotj-theme: put the LotJ console look on now (theme + retro terminal font);
-- lotj-theme off: back to MudForge's default Forge theme. t(key, vars): the strings (I18N-02).
lotjThemeCommand = function(args, t)
  local word, rest = (type(args) == "string" and args or ""):match("^%s*(%S*)%s*(.-)%s*$")
  if word == "off" then
    setTheme("forge")
    local cleared = consoleFrames and consoleFrames.clear() or {}
    print(t("out.theme.off", { frames = table.concat(cleared, ", ") }))
    return
  end
  if word == "widget" then
    if rest == "" then
      print(t("out.theme.widget.usage"))
      return
    end
    local done = consoleFrames and consoleFrames.apply({ rest }) or {}
    print(t(#done > 0 and "out.theme.widget.on" or "out.theme.widget.missing", { id = rest }))
    return
  end
  local themeId = registerLOTJTheme()
  if setWidgetAppearance then setWidgetAppearance("terminal", { fontFamily = "fixedsys" }) end
  local framed = consoleFrames and consoleFrames.apply() or {}
  print(t(themeId and "out.theme.applied" or "out.theme.refused"))
  print(t("out.theme.framed", { list = #framed > 0 and table.concat(framed, ", ") or t("out.theme.none") }))
  print(t("out.theme.more"))
end

-- ── Widget Event Registration ──────────────────────────────────
registerWidgetEvents = function()
  -- Ship HUD click events
  registerWidgetEvent(WIDGET_SHIP_HUD, "click", function(data)
    handleShipHUDClick(data)
    focusPrompt()
  end)

  -- Space radar click events (target selection)
  registerWidgetEvent(WIDGET_SPACE_RADAR, "click", function(data)
    handleRadarClick(data)
    focusPrompt()
  end)
end

-- ── MudForge hooks: each one publishes a bus event (FND-03) ──
function onConnect(sessionId)
  -- Re-register theme on reconnect
  registerLOTJTheme()
  loadSavedState()
  local session = getSession()
  if events and session and session.id == sessionId and session.connected then
    events.publish("session:connected", sessionId)
  end
end

function onDisconnect(sessionId)
  local session = getSession()
  if events and (not session or (session.id == sessionId and not session.connected)) then
    events.publish("session:disconnected", sessionId)
  end
end

function onLine(sessionId, rawLine, cleanLine)
  local session = getSession()
  if not events or not session or not session.connected or session.id ~= sessionId then return end
  -- Own terminal: the id is taken first so a subscriber can retract the line
  -- later; a line a subscriber hides never reaches it.
  local id = ownTerminal.app.reserve()
  -- DECK-29: every line is part of a command's answer, the hidden ones too.
  ownTerminal.app.heard(cleanLine)
  if events.publish("line", cleanLine, id, rawLine) == false then return false end
  ownTerminal.app.line(rawLine, id, cleanLine)
end

function onCommand(sessionId, command)
  -- I18N-03: a Portuguese command word goes to the game as the LotJ command.
  -- I18N-04: free text goes to be translated first ("\" before a line: as typed).
  if events and events.ptSpeech and events.ptSpeech(command) then return false end
  local english = events and events.ptCommand and events.ptCommand(command)
  if english then
    send(english)
    return false
  end
end

function onSend(sessionId, text)
  if events then events.publish("send", text) end
end



function onSaveState(sessionId)
  -- Persist combat state, crafting timers, faction data
end



function cleanup()
  -- Clean up widget event handlers, timers, etc.
end

-- ── Placeholder handlers ───────────────────────────────────────
handleShipHUDClick = function(data) end
handleRadarClick = function(data) end
loadSavedState = function() end
