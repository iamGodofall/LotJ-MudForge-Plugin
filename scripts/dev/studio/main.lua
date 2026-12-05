-- Plugin Studio check (DECK-4): one deck part (or the full deck) with the
-- real modules, wired to the GMCP and game lines Studio's stand-in game
-- sends. scripts/dev/bundle_part.py puts this after the bundled modules;
-- @PART@ is the part ("full" for the whole deck).
-- Studio sends Char.Vitals as { hp, maxhp, mp, maxmp, mv, maxmv }; LotJ
-- sends { hp, maxHp, mana, maxMana, move, maxMove }: both are read here.

local PART = "@PART@"

function init()
  local deckRules = loadModule("src/domain/deck.lua")
  local deckApplication = loadModule("src/application/deck.lua")
  local deckWidget = loadModule("src/adapters/ui/lotj-deck.lua")
  local deckGraphics = loadModule("src/adapters/ui/lotj-graphics.lua")
  local uiKit = loadModule("src/adapters/ui/lotj-ui-kit.lua")
  local uiFont = loadModule("src/adapters/ui/lotj-ui-font.lua")
  local vitalsHud = loadModule("src/domain/vitals-hud.lua")
  local shipHud = loadModule("src/domain/ship-hud.lua")
  local flightGates = loadModule("src/domain/flight-gates.lua")
  local terminalRules = loadModule("src/domain/terminal-buffer.lua")
  local terminalApplication = loadModule("src/application/terminal.lua")
  local terminalComponent = loadModule("src/adapters/ui/lotj-terminal.lua")

  local terminal = terminalComponent.create({
    newApp = function(publish)
      return terminalApplication.new({ rules = terminalRules, publish = publish,
        schedule = function(ms, callback)
          local timer = addTimer(ms, callback)
          return timer ~= nil and timer ~= ""
        end,
        run = function(command) (executeCommand or send)(command) end })
    end,
  })
  local deckApp
  local deck = deckWidget.create({
    kit = uiKit, font = uiFont, aurebesh = true, size = getWindowSize, terminal = terminal, graphics = deckGraphics,
    only = PART ~= "full" and PART or nil, narrow = deckRules.NARROW,
    newApp = function(publish)
      return deckApplication.new({ rules = deckRules, publish = publish,
        send = function(command) return send(command) ~= false end })
    end,
  })
  if not deck then return end
  deckApp = deck.app

  local vitals, ship, shipState = nil, nil, nil
  onGMCPUpdate("Char.Vitals", function(data)
    if type(data) ~= "table" then return end
    vitals = vitalsHud.merge(vitals, {
      hp = data.hp, maxHp = data.maxHp or data.maxhp,
      move = data.move or data.mv, maxMove = data.maxMove or data.maxmv,
      mana = data.mana or data.mp, maxMana = data.maxMana or data.maxmp,
    })
    deckApp.vitals(vitalsHud.view(vitals))
  end)
  onGMCPUpdate("Ship.Info", function(data)
    ship = shipHud.merge(ship, data)
    shipState = flightGates.ship(data, shipState)
    deckApp.ship(shipState, shipHud.view(ship))
  end)
  onGMCPUpdate("Char.Enemy", function(data) deckApp.enemy(vitalsHud.enemy(data)) end)
  onGMCPUpdate("Room.Info", function(data)
    if type(data) ~= "table" then return end
    local exits = {}
    for dir in pairs(type(data.exits) == "table" and data.exits or {}) do exits[#exits + 1] = { dir = dir } end
    deckApp.room({ name = data.name, planet = data.planet, exits = exits, description = {}, entities = {} })
  end)
  -- Each stand-in game line reaches the RP LOG.
  function onLine(_, rawLine)
    local id = terminal.app.reserve()
    terminal.app.line(rawLine, id, rawLine)
  end
  print("LOTJ Studio check · part: " .. PART)
end
