-- GMCP adapter (FND-02/03): the single onGMCPUpdate listener for each package
-- the plugin reads publishes "gmcp:<package>" on the application event bus.
-- install(onGMCPUpdate, events, packages, around) registers them once;
-- around(fn), when given, runs each packet's listeners (PERF-02: the deck
-- publishes one view per packet).

local PACKAGES = { "Char.Vitals", "Ship.Info", "Ship.System", "Galaxy.Systems",
  "Char.Enemy", "Char.Info", "Char.Chat" }

local function install(onGMCPUpdate, events, packages, around)
  for _, package in ipairs(packages or PACKAGES) do
    onGMCPUpdate(package, function(data)
      local function publish() events.publish("gmcp:" .. package, data) end
      if around then around(publish) else publish() end
    end)
  end
end

-- replay(getGMCPData, events, roomInfo): a plugin loaded mid-session gets
-- GMCP only on the next change, so MudForge's stored packets are published
-- now (Room.Info goes to its own listener, the ground map's roomInfo).
-- Not Ship.Info: LotJ never empties it when you leave a ship, so a stored
-- packet can be stale; the next real one arrives once you are aboard.
local REPLAY = { "Char.Info", "Char.Vitals", "Char.Enemy" }
local function replay(getGMCPData, events, roomInfo)
  if not getGMCPData then return end
  local function publish(package)
    local data = getGMCPData(package)
    if data ~= nil then events.publish("gmcp:" .. package, data) end
  end
  for _, package in ipairs(REPLAY) do publish(package) end
  local room = getGMCPData("Room.Info")
  if room ~= nil then roomInfo(room) end
end

return { install = install, replay = replay, PACKAGES = PACKAGES }
