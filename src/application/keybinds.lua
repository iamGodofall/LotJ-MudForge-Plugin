-- Key binding use case (ROOM-05, COMMS-03).
-- Ports: bindings (src/domain/keybinds.lua), addMacro(key, action, options) -> id,
-- enableMacro(id), disableMacro(id), setting(key) -> boolean,
-- onChange(key, listener), selectTab(index).
-- Text bindings are typed commands (MudForge sendTo "command"), so the
-- player's own aliases still apply, as with the upstream Mudlet keys.
-- A plugin macro cannot take a key the player bound in Settings: theirs wins.

local function new(ports)
  local ids = {}

  local function install()
    for _, binding in ipairs(ports.bindings.list) do
      local action = binding.command
      if binding.tab then
        local tab = binding.tab
        action = function() ports.selectTab(tab) end
      end
      local id = ports.addMacro(binding.key, action, {
        name = "LOTJ " .. binding.key, enabled = ports.setting(binding.setting) == true,
        description = binding.command or ("Comms Hub tab " .. binding.tab),
      })
      local list = ids[binding.setting] or {}
      ids[binding.setting] = list
      list[#list + 1] = id
    end
    for setting, list in pairs(ids) do
      ports.onChange(setting, function(on)
        local toggle = on and ports.enableMacro or ports.disableMacro
        for _, id in ipairs(list) do toggle(id) end
      end)
    end
    return ids
  end

  return { install = install }
end

return { new = new }
