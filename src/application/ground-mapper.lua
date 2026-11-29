-- Ground automapper use case (ROOM-03): Room.Info builds the MudForge map
-- like the upstream lotj-mudlet-ui mapper; amenity lines mark rooms; a map
-- click walks there.
--
-- ports:
--   rules     src/domain/ground-mapper.lua
--   classify  game-line classify(line, context) → { kind, event, data } (FND-05)
--   setting   setting(key) → boolean (automap, map_click_walk)
--   map       MudForge mapper adapter (src/adapters/ui/lotj-ground-map.lua):
--     exists(vnum) → bool; room(vnum) → { x, y, z, area } | nil;
--     stubs(vnum) → list of short dirs; add(vnum, fields) → bool;
--     stub(vnum, dir); door(vnum, dir); exit(from, dir, to); here(vnum);
--     symbol(vnum, symbol); walk(vnum, done(result))
--   report    report(text) — tells the player why a click walk failed
local QUEUE = 10

local function new(ports)
  local rules, map = ports.rules, ports.map
  local info = {}       -- the current room's Room.Info, merged across packets
  local pending = {}    -- fields sent since the last vnum
  local moves = {}      -- upstream lastMoveDirs
  local current         -- vnum of the room we are in
  local shipName        -- upstream currentShipName

  -- sent(command): a command on its way to the game (upstream pushMoveDir).
  local function sent(command)
    local move = rules.dir(command)
    if not move then return false end
    moves[#moves + 1] = move
    if #moves > QUEUE then table.remove(moves, 1) end
    return true
  end

  local function lastRoom(trusted)
    if not trusted or not current then return nil end
    local room = map.room(current)
    if not room then return nil end
    return { vnum = current, x = room.x, y = room.y, z = room.z, area = room.area, stubs = map.stubs(current) }
  end

  -- roomInfo(packet): one Room.Info packet. The vnum comes last (upstream),
  -- so fields sent without a vnum wait for it. A new vnum starts the room
  -- from those fields only: upstream reads gmcp.Room.Info as sent, so a room
  -- without planet is aboard a ship. A packet for the same room merges.
  local function roomInfo(packet)
    if type(packet) ~= "table" then return nil end
    if packet.vnum == nil then
      for key, value in pairs(packet) do info[key], pending[key] = value, value end
      return nil
    end
    local vnum = rules.vnum(packet.vnum)
    if vnum ~= current then info = pending end
    pending = {}
    for key, value in pairs(packet) do info[key] = value end
    if not vnum then return nil end
    local move, rest, trusted = rules.settleMove(moves, (rules.exits(info.exits)))
    moves = rest
    if vnum == current then return vnum end
    local plan = rules.plan(info, lastRoom(trusted), move, shipName)
    if ports.setting("automap") then
      if not map.exists(vnum) then
        map.add(vnum, { name = plan.name, area = plan.area, x = plan.x, y = plan.y, z = plan.z })
        for _, short in ipairs(plan.stubs) do map.stub(vnum, short) end
        for _, short in ipairs(plan.doors) do map.door(vnum, short) end
      end
      if plan.link then
        map.exit(plan.link.from, plan.link.dir, vnum)
        if plan.link.back then map.exit(vnum, plan.link.back, plan.link.from) end
      end
    end
    if map.exists(vnum) then map.here(vnum) end
    current = vnum
    return vnum
  end

  -- readLine(line): mapper lines from FND-05 (enter/exit ship, invalid move,
  -- amenity). Returns true when the line changed the mapper.
  local function readLine(line)
    local found = ports.classify(line, { roomName = info.name })
    if found.kind ~= "room" then return false end
    if found.event == "enterShip" then
      shipName = found.data.ship
    elseif found.event == "exitShip" then
      shipName = nil
    elseif found.event == "invalidMove" then
      table.remove(moves, 1) -- upstream popMoveDir
    elseif found.event == "amenity" and current and map.exists(current) then
      map.symbol(current, found.data.symbol)
    else
      return false
    end
    return true
  end

  -- click(vnum): a room clicked on the map; walk there (upstream gotoVnum).
  local function click(vnum)
    vnum = rules.vnum(vnum)
    if not vnum or not ports.setting("map_click_walk") or vnum == current then return false end
    map.walk(vnum, function(result)
      if type(result) == "table" and result.success == false then
        ports.report("no path to room " .. vnum .. ": " .. tostring(result.error))
      end
    end)
    return true
  end

  return { sent = sent, roomInfo = roomInfo, readLine = readLine, click = click,
    current = function() return current end }
end

return { new = new }
