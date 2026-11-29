-- GMCP adapter (FND-02/03): the single onGMCPUpdate listener for each package
-- the plugin reads publishes "gmcp:<package>" on the application event bus.
-- install(onGMCPUpdate, events, packages) registers them once.

local PACKAGES = { "Char.Vitals", "Ship.Info", "Ship.System", "Galaxy.Systems",
  "Char.Enemy", "Char.Info", "Char.Chat" }

local function install(onGMCPUpdate, events, packages)
  for _, package in ipairs(packages or PACKAGES) do
    onGMCPUpdate(package, function(data) events.publish("gmcp:" .. package, data) end)
  end
end

return { install = install, PACKAGES = PACKAGES }
