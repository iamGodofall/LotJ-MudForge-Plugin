-- lotj-ground-map.lua
-- LOTJ Ground Map widget using MudForge type="map" and the Mapper API (§11.5).
-- ROOM-03: the MudForge side of the ground automapper. It owns the only
-- Room.Info listener, feeds the automapper use case and adapts its map port
-- to the Mapper API. Room ids are numbers end to end: the old text triggers
-- ("You enter …", "The room is …") passed room names where vnums belong and
-- had no upstream source, so they are gone.
-- Part of the LotJ MudForge Plugin

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local createWidget = host.createWidget or createWidget
local onGMCPUpdate = host.onGMCPUpdate or onGMCPUpdate
-- Mapper API writes and reads (guide §11.5). The DEV harness records them so
-- scenarios never touch the player's real map.
local onMapReady = host.onMapReady or onMapReady
local roomExists = host.roomExists or roomExists
local getMapRoom = host.getMapRoom or getMapRoom
local getExitStubs = host.getExitStubs or getExitStubs
local addMapRoom = host.addMapRoom or addMapRoom
local setExitStub = host.setExitStub or setExitStub
local setDoor = host.setDoor or setDoor
local setMapExit = host.setMapExit or setMapExit
local getPlayerRoom = host.getPlayerRoom or getPlayerRoom
local setPlayerRoom = host.setPlayerRoom or setPlayerRoom
local setRoomSymbol = host.setRoomSymbol or setRoomSymbol
local walkTo = host.walkTo or walkTo

local groundMap = nil
local mapInitialized = false
local mapGeneration = 0
local mapper = nil
local roomInfoListener = nil -- the Room.Info listener, set by initGroundMap

-- Amenity symbols from the upstream mapper (amenityEnvCodes), coloured with
-- the plugin palette (Okabe-Ito, WCAG AA).
local AMENITY_COLORS = {
  B = "#CC79A7", H = "#D55E00", L = "#94A3B8", W = "#009E73", P = "#56B4E9", T = "#E69F00",
}

-- The automapper's map port (src/application/ground-mapper.lua) on the
-- Mapper API. Every call waits for onMapReady (guide §11.5 rule 1).
local function ready() return groundMap ~= nil and mapInitialized end
local port = {
  exists = function(vnum) return ready() and roomExists(vnum) == true end,
  room = function(vnum)
    local room = ready() and getMapRoom(vnum)
    if not room then return nil end
    return { x = room.x, y = room.y, z = room.z, area = room.area }
  end,
  -- getExitStubs is 0-indexed: ipairs reads it correctly (guide §11.5 rule 2).
  stubs = function(vnum)
    local list = {}
    for _, dir in ipairs(ready() and getExitStubs(vnum) or {}) do list[#list + 1] = dir end
    return list
  end,
  add = function(vnum, fields) return ready() and addMapRoom(vnum, fields) end,
  stub = function(vnum, dir) return ready() and setExitStub(vnum, dir, true) end,
  door = function(vnum, dir) return ready() and setDoor(vnum, dir, 2) end,
  exit = function(from, dir, to) return ready() and setMapExit(from, dir, to) end,
  here = function(vnum)
    if ready() and getPlayerRoom() ~= vnum then setPlayerRoom(vnum) end
  end,
  symbol = function(vnum, symbol)
    return ready() and setRoomSymbol(vnum, symbol, AMENITY_COLORS[symbol])
  end,
  walk = function(vnum, done) if ready() then walkTo(vnum, done) end end,
}

--- Handle map click events: walk there (ROOM-03).

-- FND-03: module functions are locals; other modules reach them only
-- through the table this file returns (no cross-module globals).
local handleMapClick, registerMapperCallbacks, initGroundMap, updateMapForRoom, toggleGroundMap, cleanupGroundMap

function handleMapClick(vnum)
  vnum = tonumber(vnum)
  if not vnum then return end
  -- FND-03: the old `lotj:target:set` emit had no listener and is gone.
  if mapper then mapper.click(vnum) end
end

--- Register Mapper API callbacks (§11.5)
function registerMapperCallbacks(publishRoom)
  -- Mapper API: onRoomChange(newVnum, oldVnum, room)
  onRoomChange(function(newVnum, oldVnum, room)
    if publishRoom then publishRoom(room) end
  end)

  -- Mapper API: onMapRoomClick(vnum)
  onMapRoomClick(function(vnum)
    handleMapClick(vnum)
  end)
end

--- Initialize the ground map widget
-- onRoomInfo(data): extra consumer of each Room.Info packet (GAL-02 planet, ROOM-01 panel).
-- groundMapper: the ROOM-03 automapper use case, built on `port`.
-- title (optional): the window title in the interface language (I18N-02).
function initGroundMap(publishRoom, onRoomInfo, groundMapper, title)
  if groundMap then return end
  groundMap = createWidget({
    type = "map",
    name = "lotj-ground-map",
    title = title or "LOTJ Ground Map", -- i18n-ok: the English default of map.window
    position = { x = 20, y = 20 },
    size = { width = 400, height = 400 },
    zIndex = 18,
    visible = false,
  })

  if not groundMap then
    print("LOTJ: Failed to create ground map widget")
    return
  end
  mapper = groundMapper

  mapGeneration = mapGeneration + 1
  local generation = mapGeneration

  -- A queued callback may run after cleanup and creation of a replacement map.
  onMapReady(function()
    if not groundMap or generation ~= mapGeneration then return end
    mapInitialized = true
    registerMapperCallbacks(publishRoom)
  end)

  -- The only Room.Info listener (one per package): feeds the automapper,
  -- then the other consumers. roomInfo(data) also replays a stored packet.
  roomInfoListener = function(data)
    if mapper then mapper.roomInfo(data) end
    if onRoomInfo then onRoomInfo(data) end
  end
  onGMCPUpdate("Room.Info", roomInfoListener)

  -- Handle window resize for map repositioning
  on("windowResize", function()
    if groundMap and mapInitialized and generation == mapGeneration then
      moveWidget(groundMap, 20, 20)
      resizeWidget(groundMap, 400, 400)
    end
  end)

  print("LOTJ: Ground map widget initialized")
end

--- Put the map cursor on an explicit numeric room id. Names never move it.
function updateMapForRoom(vnum)
  if type(vnum) ~= "number" then return false end
  if not port.exists(vnum) then return false end
  port.here(vnum)
  return true
end

local function openGroundMap()
  if groundMap then showWidget(groundMap, true) end
end

--- Toggle map visibility
function toggleGroundMap()
  if not groundMap then return end
  local visible = getWidgetProperty(groundMap, "visible")
  if visible then
    hideWidget(groundMap)
  else
    showWidget(groundMap)
  end
end

--- Cleanup ground map resources
function cleanupGroundMap()
  if groundMap then
    destroyWidget(groundMap)
    groundMap = nil
  end
  mapInitialized = false
  mapper = nil
end

return {
  init = initGroundMap,
  toggle = toggleGroundMap,
  open = openGroundMap,
  cleanup = cleanupGroundMap,
  handleMapClick = handleMapClick,
  updateMapForRoom = updateMapForRoom,
  port = port,
  -- roomInfo(data): a stored Room.Info packet, as if it had just arrived.
  roomInfo = function(data) if roomInfoListener then roomInfoListener(data) end end,
}
