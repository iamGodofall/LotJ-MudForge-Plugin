-- Autoflight rules (src/domain/autoflight.lua, NAV-11): the upstream
-- Autoflight 2.0 lines and commands.
local rules = dofile("src/domain/autoflight.lua")

do
  local cases = {
    { "You open the hatch on the X-Wing 'Red Five'.", "hatchOpen" },
    { "It's already open!", "hatchOpen" },
    { "I see no Red Five here.", "noShip" },
    { "The hatch display flicks on: 'Invalid access attempt'", "badCode" },
    { "The ship leaves the platform far behind as it flies into space.", "launched" },
    { "You use the datapad to lookup the information.", "showStart" },
    { "Use 'SHOWPLANET <planet> NEWS' for current events.", "showEnd" },
    { "[Status]: Hyperspace calculations have been completed.", "hyperReady" },
    { "You can't figure out which lever to use.", "hyperReady" },
    { "You are too close to Coruscant to make the jump to lightspeed!", "hyperWait" },
    { "Please wait until the ship has finished its current maneuver.", "hyperWait" },
    { "Warning - Not enough fuel to complete the jump to hyperspace!", "noFuel" },
    { "[Squadron] Wedge: Heads up, I won't have the fuel for that jump.", "noFuel" },
    { "The ship lurches slightly as it comes out of hyperspace.", "outOfHyper" },
    { "You begin orbiting Corellia.", "orbit" },
    { "Possible choices for Corellia:", "padsStart" },
    { "Restricted Landing pad. Limited to clans members and ships only.", "restricted" },
    { "Landing sequence complete.", "landed" },
  }
  for _, case in ipairs(cases) do assert(rules.classify(case[1]) == case[2], case[1]) end
  local event, data = rules.classify("Starsystem: Corellia system")
  assert(event == "system" and data.system == "Corellia", "upstream keeps all but the last word")
  event, data = rules.classify("Coordinates: 10 -20 30")
  assert(event == "coords" and data.x == "10" and data.y == "-20" and data.z == "30")
  event, data = rules.classify("Coronet City (Max: Freighter)")
  assert(event == "pad" and data.pad == "Coronet City")
  assert(select(2, rules.classify("Treasure Ship Row (All Sizes)")).pad == "Treasure Ship Row")
  assert(rules.classify("Ana waves.") == nil and rules.classify(nil) == nil)
  print("PASS: the Autoflight 2.0 lines")
end

do
  local config = { ship = "Red Five", enter = { "n", "u" }, exit = { "d", "s" } }
  local board = rules.board(config)
  assert(table.concat(board, ";") == 'refuel "Red Five" full;enter "Red Five";close;n;u;autopilot off;pilot;launch;autorecharge on')
  local off = rules.disembark(config)
  assert(table.concat(off, ";") == "autopilot on;d;s;open;leave;close Red Five;refuel 'Red Five' full")
  assert(rules.calculate("Corellia", "10", "-20", "30") == 'calculate "Corellia" 10 -20 530')
  assert(rules.calculate(nil, "1", "2", "3") == nil and rules.calculate("C", "1", "2", "x") == nil)
  assert(rules.open("Red Five") == 'open "Red Five"' and rules.showplanet("Corellia") == 'showplanet "Corellia"')
  assert(rules.course("Corellia") == 'course "Corellia"' and rules.land("Corellia") == 'land "Corellia"')
  assert(rules.land("Corellia", "Coronet City") == 'land "Corellia" Coronet City')
  print("PASS: the Autoflight 2.0 command sequences")
end
