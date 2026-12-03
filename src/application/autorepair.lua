-- Autorepair use case (UTIL-04): `lotj-repair add <item> | list | clear |
-- start | stop` repairs a list of worn armor one piece at a time.
-- repairarmor is not a skill HELP BOTTING lets a client automate, so this
-- runs only while the player is at the screen: it will not start, and it
-- stops, while the character is AFK or under the game's BOTTING flag.
-- ports: rules (src/domain/autorepair.lua), send(command) -> boolean,
-- report(text), present() -> boolean, load() -> list | nil, save(list);
-- t(key, vars, default) (I18N-02, optional): the reports by repair.* key.

local function new(ports)
  local rules = ports.rules
  local stored = ports.load()
  local list = {}
  for _, item in ipairs(type(stored) == "table" and stored or {}) do list[#list + 1] = item end
  local index -- the item being repaired, or nil when idle
  local api = {}

  -- say(key, default, vars): the text in the player's language (ports.t, I18N-02), else the English here.
  local function say(key, default, vars)
    if ports.t then return ports.t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end
  local function report(key, default, vars) ports.report(say("repair.line", "LOTJ repair · %{text}", { text = say(key, default, vars) })) end

  local function sendAll(commands)
    for _, command in ipairs(commands) do
      if not ports.send(command) then index = nil; report("repair.offline", "offline: stopped"); return false end
    end
    return true
  end

  local function start()
    if #list == 0 then report("repair.empty.add", "the list is empty: lotj-repair add <item>"); return false end
    if not ports.present() then report("repair.present", "not while AFK or botting: repairarmor is not a bot skill"); return false end
    index = 1
    return sendAll(rules.step(nil, list[1]))
  end

  -- line(text): one game line.
  function api.line(text)
    if not index or not rules.done(text) then return end
    if not ports.present() then index = nil; report("repair.afk", "stopped: AFK or botting"); return end
    local previous = list[index]
    index = index + 1
    local item = list[index]
    if not item then index = nil end
    sendAll(rules.step(previous, item))
    if not item then report("repair.done", "every item on the list is repaired") end
  end

  local commands = {
    add = function(rest)
      if rest == "" then return api.command("help") end
      list[#list + 1] = rest
      ports.save(list)
      report("repair.added", "%{item} added (%{count})", { item = rest, count = #list })
      return true
    end,
    list = function()
      if #list == 0 then report("repair.empty", "the list is empty"); return true end
      local lines = {}
      for i, item in ipairs(list) do lines[i] = i .. ". " .. item end
      report("repair.list", "%{list}", { list = table.concat(lines, " · ") })
      return true
    end,
    clear = function()
      list, index = {}, nil
      ports.save(list)
      report("repair.cleared", "list cleared")
      return true
    end,
    start = start,
    stop = function()
      if not index then report("repair.idle", "nothing running"); return false end
      index = nil
      report("repair.stopped", "stopped")
      return true
    end,
  }

  -- command(words): the lotj-repair arguments.
  function api.command(words)
    local verb, rest = (type(words) == "string" and words or ""):match("^%s*(%S*)%s*(.-)%s*$")
    local run = commands[verb:lower()]
    if run then return run(rest) end
    report("repair.usage", "use: lotj-repair add <item> | list | clear | start | stop (armor and containers; needs a sewing kit)")
    return false
  end

  function api.running() return index ~= nil end

  return api
end

return { new = new }
