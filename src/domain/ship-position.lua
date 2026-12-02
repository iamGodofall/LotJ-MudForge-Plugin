local function coordinate(value)
  if type(value) ~= "number" then return nil end
  if value ~= value or value == math.huge or value == -math.huge then return nil end
  return value
end

local function observe(x, y, z)
  x, y, z = coordinate(x), coordinate(y), coordinate(z)
  if x == nil or y == nil or z == nil then return nil end
  return { x = x, y = y, z = z }
end

-- readout(line): the line LotJ prints on each flight update (live 2026-12-02)
-- "Speed: 75  Fuel Level: 97%  Coords: 4337 6405 3400" -> { speed, fuel, x, y, z };
-- Ship.Info carries no position, so this is where the ship is.
local function readout(line)
  if type(line) ~= "string" then return nil end
  local speed, fuel, x, y, z = line:match("^%s*Speed:%s*(%d+)%s+Fuel Level:%s*(%d+)%%%s+Coords:%s*(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)%s*$")
  if not speed then return nil end
  return { speed = tonumber(speed), fuel = tonumber(fuel), x = tonumber(x), y = tonumber(y), z = tonumber(z) }
end

return { observe = observe, readout = readout }
