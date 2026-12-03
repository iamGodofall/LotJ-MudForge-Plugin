-- Game state use case (deck requirements): the facts src/domain/requirements.lua
-- reads, merged from GMCP and from the output of read-only status commands.
--   Ship.Info  -> aboard, piloting, space (through flight-gates ship())
--   Char.Enemy -> combat (an opponent is named)
--   Room.Info  -> exits (how many)
--   Char.Info  -> the character; a new one is a login
--   Char.Vitals carries no field the requirements read (no position), so it
--   changes nothing yet; every other package is ignored too.
--   score -> position; inventory + equipment -> holds; equipment -> wields;
--   practice -> skills (the learned skills, a set of lower-case names);
--   `practice <class>` lists one class only, and its output looks the same, so
--   command(text) notes that the player typed one: that answer is added to the
--   set instead of replacing it (live 2026-12-03: the skills bar shrank to COMBAT).
-- Learned facts (from status commands) are saved per character and loaded at
-- start; GMCP facts are live only.
--
-- Probes: at login, each status command whose facts some action needs and
-- that is still unknown is queued; refresh() (`lotj-refresh`) queues all of
-- them. Nothing else sends on its own: LotJ has not confirmed that a client
-- may (docs/lotj-questions.md #1). One probe runs at a time, an answer window
-- closes it if the game never answers, and the next waits THROTTLE_MS.
-- readLine(line) is true for the lines that answer a probe, so a later step
-- can keep them off the RP LOG. A status command the player typed is still
-- read, but its lines are not marked.
--
-- Ports: ship(packet, previous) -> ship state (src/domain/flight-gates.lua);
-- parsers (src/adapters/text/status-output.lua: COMMANDS, FACTS, parser(cmd));
-- needed() -> { [fact] = true } (requirements rules.needed());
-- load() -> saved table or nil; save(table) -> boolean;
-- send(command) -> boolean (false: offline, the queue is dropped);
-- schedule(ms, callback) -> cancel function, or nil when timers are unavailable;
-- changed() (optional): a learned fact changed, so the screen redraws.

local WINDOW_MS, THROTTLE_MS = 3000, 1500
local LEARNED = { "position", "carried", "worn", "wields", "skills" }
-- The stored field that says a command was answered.
local ANSWERED = { score = "position", inventory = "carried", equipment = "worn", practice = "skills" }

local function count(exits)
  local n = 0
  for _ in pairs(exits) do n = n + 1 end
  return n
end

local function new(ports)
  local parsers = ports.parsers
  local live = {}          -- aboard, piloting, space, combat, exits
  local learned = {}       -- character, position, carried, worn, wields
  local shipState, character
  local queue, probe, capture, throttled = {}, nil, nil, false
  local filtered = false   -- the last `practice` typed named a class
  local app = {}

  local stored = ports.load()
  if type(stored) == "table" then
    learned.character = stored.character
    -- Not the posture: it is live, and a stored one is stale after a reload
    -- (live 2026-12-03: STAND while standing); score or a posture line tells it again.
    for _, key in ipairs(LEARNED) do if key ~= "position" then learned[key] = stored[key] end end
  end

  local function save()
    local data = { character = learned.character }
    for _, key in ipairs(LEARNED) do data[key] = learned[key] end
    ports.save(data)
  end

  -- facts(): the state for requirements.allowed(); nil means unknown.
  function app.facts()
    local holds
    if learned.carried and learned.worn then
      holds = {}
      for _, name in ipairs(learned.carried) do holds[#holds + 1] = name end
      for _, name in ipairs(learned.worn) do holds[#holds + 1] = name end
    end
    return { aboard = live.aboard, piloting = live.piloting, space = live.space, combat = live.combat,
      roomFlags = live.roomFlags,
      exits = live.exits, position = learned.position, holds = holds, wields = learned.wields, skills = learned.skills }
  end

  local pump

  local function endProbe()
    if probe.cancel then probe.cancel() end
    probe, throttled = nil, true
    local timer = ports.schedule(THROTTLE_MS, function() throttled = false; pump() end)
    if not timer then queue, throttled = {}, false end
  end

  local function learn(command, facts, partial)
    if command == "score" then learned.position = facts.position end
    if command == "inventory" then learned.carried = facts.carried end
    if command == "equipment" then learned.worn, learned.wields = facts.worn, facts.wields end
    if command == "practice" then
      if partial and learned.skills then
        for name in pairs(facts.skills) do learned.skills[name] = true end
      else
        learned.skills = facts.skills
      end
    end
    save()
    if ports.changed then ports.changed() end
  end

  local function finish()
    local done = capture
    capture = nil
    learn(done.command, done.parser.facts(done.lines), done.partial)
    if done.probe then endProbe() end
  end

  function pump()
    if probe or throttled or #queue == 0 then return end
    local command = table.remove(queue, 1)
    if not ports.send(command) then queue = {}; return end
    probe = { command = command }
    probe.cancel = ports.schedule(WINDOW_MS, function()
      probe.cancel = nil
      if capture and capture.probe then return finish() end
      endProbe()
    end)
  end

  local function enqueue(command)
    if probe and probe.command == command then return end
    for _, queued in ipairs(queue) do if queued == command then return end end
    queue[#queue + 1] = command
  end

  -- login(): probe the unknown facts the actions need.
  local function login()
    local needed = ports.needed()
    for _, command in ipairs(parsers.COMMANDS) do
      local wanted = false
      for _, fact in ipairs(parsers.FACTS[command]) do wanted = wanted or needed[fact] == true end
      if wanted and learned[ANSWERED[command]] == nil then enqueue(command) end
    end
    pump()
  end

  -- refresh(): the player asked (`lotj-refresh`): probe every status command.
  function app.refresh()
    for _, command in ipairs(parsers.COMMANDS) do enqueue(command) end
    pump()
  end

  local observers = {
    ["Ship.Info"] = function(data)
      shipState = ports.ship(data, shipState)
      live.aboard = shipState.aboard
      live.piloting, live.space = shipState.piloting == true, shipState.space == true
    end,
    ["Char.Enemy"] = function(data) live.combat = type(data) == "table" and type(data.name) == "string" end,
    ["Room.Info"] = function(data)
      if type(data) == "table" and type(data.exits) == "table" then live.exits = count(data.exits) end
    end,
    ["Char.Info"] = function(data)
      local name = type(data) == "table" and data.name
      if type(name) ~= "string" or name == "" or name == character then return end
      character = name
      if learned.character ~= name then
        learned = { character = name }
        save()
      end
      login()
    end,
  }

  -- observe(package, data): one decoded GMCP packet.
  function app.observe(package, data)
    local observer = observers[package]
    if observer then observer(data) end
  end

  local function starts(line)
    for _, command in ipairs(parsers.COMMANDS) do
      if parsers.parser(command).starts(line) then return command end
    end
    return nil
  end

  -- readLine(line): true when the line answers a probe (a later step hides it).
  function app.readLine(line)
    local posture = parsers.position and parsers.position(line)
    if posture and posture ~= learned.position then
      learned.position = posture
      save()
      if ports.changed then ports.changed() end
    end
    if capture and capture.parser.part(line) then
      capture.lines[#capture.lines + 1] = line
      return capture.probe
    end
    if capture then finish() end
    local command = starts(line)
    if not command then return false end
    local asked = probe ~= nil and probe.command == command
    capture = { command = command, parser = parsers.parser(command), lines = { line }, probe = asked }
    if command == "practice" and not asked then capture.partial, filtered = filtered, false end
    return asked
  end

  -- command(text): a line the player sent. `practice <class>` (or an
  -- abbreviation such as `prac combat`) marks the next practice answer as one class.
  function app.command(text)
    if type(text) ~= "string" then return end
    local verb, rest = text:lower():match("^%s*(%a+)%s*(.-)%s*$")
    if verb and #verb >= 3 and ("practice"):sub(1, #verb) == verb then filtered = rest ~= "" end
  end

  -- roomFlags(set): the flags on the room's name line ([HOTEL], [BANK] ...); nil while unknown.
  function app.roomFlags(set)
    live.roomFlags = type(set) == "table" and set or nil
  end

  -- pending(): the running probe, then the queued ones.
  function app.pending()
    local out = {}
    if probe then out[1] = probe.command end
    for _, command in ipairs(queue) do out[#out + 1] = command end
    return out
  end

  return app
end

return { new = new, WINDOW_MS = WINDOW_MS, THROTTLE_MS = THROTTLE_MS }
