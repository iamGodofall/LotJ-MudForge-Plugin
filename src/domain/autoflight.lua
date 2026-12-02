-- Autoflight rules (NAV-11): LotJCommunity Autoflight 2.0. Pure.
-- The lines are the upstream triggers (exact text or the same regex as Lua
-- patterns); the commands are the upstream ones, each a LotJ help topic
-- (OPEN, ENTER LEAVE, REFUEL, PILOT, AUTOPILOT, LAUNCH, AUTORECHARGE,
-- SHOWPLANET, CALCULATE, HYPERSPACE, COURSE, LAND).

local unpack = table.unpack or unpack

local EXACT = {
  ["It's already open!"] = "hatchOpen",
  ["The hatch display flicks on: 'Invalid access attempt'"] = "badCode",
  ["The ship leaves the platform far behind as it flies into space."] = "launched",
  ["You use the datapad to lookup the information."] = "showStart",
  ["Use 'SHOWPLANET <planet> NEWS' for current events."] = "showEnd",
  ["[Status]: Hyperspace calculations have been completed."] = "hyperReady",
  ["You can't figure out which lever to use."] = "hyperReady",
  ["Please wait until the ship has finished its current maneuver."] = "hyperWait",
  ["Warning - Not enough fuel to complete the jump to hyperspace!"] = "noFuel",
  ["The ship lurches slightly as it comes out of hyperspace."] = "outOfHyper",
  ["Restricted Landing pad. Limited to clans members and ships only."] = "restricted",
  ["Landing sequence complete."] = "landed",
}

-- { pattern, event, captures -> data }
local PATTERNS = {
  { "^You open the hatch on .+ '.+'%.$", "hatchOpen" },
  { "^I see no .+ here%.$", "noShip" },
  { "^Starsystem: (.*) (.*)$", "system", function(name) return { system = name } end },
  { "^Coordinates: (.*) (.*) (.*)$", "coords", function(x, y, z) return { x = x, y = y, z = z } end },
  { "^You are too close to .+ to make the jump to lightspeed!$", "hyperWait" },
  { "^%[Squadron%] .+: Heads up, I won't have the fuel for that jump%.$", "noFuel" },
  { "^You begin orbiting", "orbit" },
  { "^Possible choices for ", "padsStart" },
  { "^(.-) %(Max: .-%)$", "pad", function(name) return { pad = name } end },
  { "^(.-) %(All Sizes%)$", "pad", function(name) return { pad = name } end },
}

-- classify(line) -> event, data | nil
local function classify(line)
  if type(line) ~= "string" then return nil end
  if EXACT[line] then return EXACT[line], {} end
  for _, rule in ipairs(PATTERNS) do
    local found = { line:match(rule[1]) }
    if found[1] then return rule[2], rule[3] and rule[3](unpack(found)) or {} end
  end
  return nil
end

local function quoted(name) return '"' .. name .. '"' end

local function append(out, list)
  for _, item in ipairs(list) do out[#out + 1] = item end
  return out
end

-- board(config): with the hatch open, into the cockpit and off the pad.
local function board(config)
  local out = { "refuel " .. quoted(config.ship) .. " full", "enter " .. quoted(config.ship), "close" }
  append(out, config.enter)
  return append(out, { "autopilot off", "pilot", "launch", "autorecharge on" })
end

-- disembark(config): landed: out through the hatch, closed and refuelled.
local function disembark(config)
  local out = append({ "autopilot on" }, config.exit)
  return append(out, { "open", "leave", "close " .. config.ship, "refuel '" .. config.ship .. "' full" })
end

-- calculate(system, x, y, z): the jump to 500 units above the planet (upstream).
local function calculate(system, x, y, z)
  local height = tonumber(z)
  if not (system and x and y and height) then return nil end
  return "calculate " .. quoted(system) .. " " .. x .. " " .. y .. " " .. (height + 500)
end

return {
  classify = classify, board = board, disembark = disembark, calculate = calculate,
  open = function(ship) return "open " .. quoted(ship) end,
  showplanet = function(planet) return "showplanet " .. quoted(planet) end,
  course = function(planet) return "course " .. quoted(planet) end,
  land = function(planet, pad) return "land " .. quoted(planet) .. (pad and (" " .. pad) or "") end,
  HYPER_RETRY_MS = 25000, PADS_MS = 1000,
}
