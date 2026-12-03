-- Comlinks per character (COMMS-02).
-- Ports: rules (src/domain/comlinks.lua), load() -> saved table,
-- save(all) -> boolean, publish(rows).
--   Each character (Char.Info.name) has its own comlinks; all of them are saved
--   in one per-world table { [character] = store } (FND-06). Lines seen before
--   the character is known are not stored. Nothing is ever sent to the game.

local function new(ports)
  local all, character = {}, nil
  local saved = ports.load()
  if type(saved) == "table" then
    for name, store in pairs(saved) do
      if type(name) == "string" and type(store) == "table" then all[name] = ports.rules.load(store) end
    end
  end

  -- say(key, default, vars): the text in the player's language (t, I18N-02), else the English here.
  local function say(key, default, vars)
    if ports.t then return ports.t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end
  local function rows()
    return ports.rules.list(all[character])
  end

  local function keep(store, lines)
    all[character] = store
    ports.publish(rows())
    if ports.save(all) ~= true then lines[#lines + 1] = say("comlinks.unsaved", "not saved: the comlinks last only for this session") end
    return lines
  end

  local function observeInfo(data)
    local name = type(data) == "table" and data.name
    if type(name) ~= "string" or name == "" or name == character then return false end
    character = name
    ports.publish(rows())
    return true
  end

  local function readLine(line)
    local item = character and ports.rules.read(line)
    local store = item and ports.rules.register(all[character], item)
    if not store then return false end
    keep(store, {})
    return true
  end

  local function command(args)
    if not character then return { say("comlinks.noCharacter", "character not known yet (Char.Info)") } end
    local store, lines = ports.rules.command(all[character], args, ports.t)
    if not store then return lines end
    return keep(store, lines)
  end

  return { observeInfo = observeInfo, readLine = readLine, command = command, rows = rows }
end

return { new = new }
