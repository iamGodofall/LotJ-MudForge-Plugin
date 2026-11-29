-- Movement state (ROOM-04): ship, follow, taxi and dark room, from the
-- upstream lotj-mudlet-ui mapper triggers (src/triggers/mapper/triggers.json)
-- as FND-05 classifies them, and from Room.Info as upstream onEnterRoom reads
-- it. Pure: every function returns a new state table.
--
-- state: ship (name from enter-ship), aboard (Room.Info has no planet),
-- following (follow target), hailed (taxi line seen, room not yet entered),
-- taxi (this room was reached by taxi), dark (pitch black line seen here).

local FIELDS = { "ship", "aboard", "following", "hailed", "taxi", "dark" }

local function copy(state)
  local out = {}
  for _, key in ipairs(FIELDS) do out[key] = state[key] end
  return out
end

local function initial()
  return { aboard = false, hailed = false, taxi = false, dark = false }
end

-- apply(state, event, data): one FND-05 room event.
local function apply(state, event, data)
  local out = copy(state)
  if event == "enterShip" then
    out.ship = data.ship
  elseif event == "exitShip" then
    out.ship = nil
  elseif event == "follow" then
    out.following = data.target
  elseif event == "taxi" then
    out.hailed = true
  elseif event == "darkRoom" then
    out.dark = true
  end
  return out
end

-- enterRoom(state, room): a new room from Room.Info. Upstream: a planet means
-- not on a ship (ship name cleared); a hail is shown on the room it reaches.
local function enterRoom(state, room)
  local out = copy(state)
  out.aboard = room.planet == nil
  if not out.aboard then out.ship = nil end
  out.taxi, out.hailed, out.dark = state.hailed == true, false, false
  return out
end

return { initial = initial, apply = apply, enterRoom = enterRoom }
