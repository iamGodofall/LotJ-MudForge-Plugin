-- Fixed deck use case: gathers what the rest of the plugin already knows
-- (vitals, ship, opponent, flight state, target, room, chat, game lines) and
-- publishes the deck view; sends the player's commands and quick keys.
-- ports:
--   rules    src/domain/deck.lua
--   publish(message)   { event = "view", view } | { event = "line", ... } | { event = "retract", ... }
--   send(command) -> true when sent
--   open(station)      FULL on a station screen: "nav" | "comms" | "datapad" | "systems"
local LOG_LIMIT = 40

local function new(ports)
  local rules = ports.rules
  local state = { channel = "all", unread = {}, log = {} }
  local seq = 0

  local function view()
    local now = rules.context({ ship = state.ship, enemy = state.enemy })
    return {
      place = now.place, combat = now.combat,
      keys = rules.quickKeys(now),
      lights = rules.lights({ shipHud = state.shipHud, flight = state.flight, target = state.target }),
      vitals = rules.vitals(state.vitals, now.place == "ship" and state.shipHud or nil),
      room = state.room or false,
      ship = now.place == "ship" and (state.shipHud or false) or false,
      enemy = state.enemy or false,
      target = state.target or false,
      radar = state.radar or false,
      channel = state.channel, unread = state.unread, log = state.log,
    }
  end
  local function refresh() ports.publish({ event = "view", view = view() }) end

  local api = {}
  function api.vitals(v) state.vitals = v; refresh() end
  function api.ship(shipState, hud) state.ship, state.shipHud = shipState, hud; refresh() end
  function api.enemy(enemy) state.enemy = enemy; refresh() end
  function api.flight(flight) state.flight = flight; refresh() end
  function api.target(target) state.target = target; refresh() end
  function api.radar(summary) state.radar = summary; refresh() end

  -- room(snapshot): the room CRT; description lines already printed in the
  -- terminal before Room.Info arrived are taken back out of it.
  function api.room(snapshot)
    state.room = snapshot
    if snapshot and snapshot.description and #snapshot.description > 0 then
      ports.publish({ event = "retract", lines = snapshot.description })
    end
    refresh()
  end

  -- chat(message): a classified chat message (src/domain/chat-line.lua).
  function api.chat(message)
    if type(message) ~= "table" then return end
    local name = rules.channel(message.channel)
    state.log[#state.log + 1] = { channel = name, sender = message.sender, text = message.text }
    if #state.log > LOG_LIMIT then table.remove(state.log, 1) end
    if name ~= "all" and state.channel ~= name then state.unread[name] = (state.unread[name] or 0) + 1 end
    refresh()
  end

  function api.selectChannel(name)
    name = rules.channel(name)
    state.channel = name
    state.unread[name] = nil
    refresh()
  end

  -- line(text, shown): one game line for the terminal; hidden lines (the
  -- room panel took them) are not shown.
  function api.line(text, shown)
    if shown == false or type(text) ~= "string" then return false end
    seq = seq + 1
    ports.publish({ event = "line", id = seq, text = text })
    return true
  end

  function api.submit(text)
    if type(text) ~= "string" or text:match("^%s*$") then return false end
    return ports.send(text) == true
  end

  function api.key(id)
    local now = rules.context({ ship = state.ship, enemy = state.enemy })
    local command = rules.command(now, id)
    if not command then return false end
    return ports.send(command) == true
  end

  function api.open(station)
    if ports.open then return ports.open(station) == true end
    return false
  end

  api.ready = refresh
  api.view = view
  return api
end

return { new = new }
