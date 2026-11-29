-- Host adapter (UTIL-08, FND-02): append(name, text) -> boolean writes to the
-- plugin's own file through MudForge's appendPluginFile; false when the API
-- is missing or the write fails.

local function appender(appendPluginFile)
  return function(name, text)
    return appendPluginFile ~= nil and appendPluginFile(name, text) == true
  end
end

return { appender = appender }
