-- GMCP support negotiation (FND-04). Port: sendGMCP(package, payload).
-- On each connection, asks the server once for the Ship and Galaxy packages,
-- as the upstream lotj-mudlet-ui does on sysProtocolEnabled
-- (src/scripts/setup/setup.lua). One Core.Supports.Set lists both, so the
-- second package cannot replace the first. The payload is a JSON array string
-- (MudForge guide: "JSON ARRAY: encode the list yourself").

local PAYLOAD = '["Ship 1", "Galaxy 1"]'

local function new(ports)
  local askedFor = nil

  local function connected(sessionId)
    if sessionId == nil or askedFor == sessionId then return false end
    askedFor = sessionId
    return ports.sendGMCP("Core.Supports.Set", PAYLOAD) ~= false
  end

  local function disconnected() askedFor = nil end

  return { connected = connected, disconnected = disconnected }
end

return { new = new, PAYLOAD = PAYLOAD }
