-- Own terminal scrollback rules. Pure: no host calls.
-- Each entry is { id = number, text = raw line with its ANSI codes, kind = "echo"? }.
-- The ids let a use case take back lines it claims after they were shown
-- (the room panel learns the room from Room.Info only after its text).
local LIMIT = 2000

-- new(limit): a capped scrollback; the oldest entry leaves first.
local function new(limit)
  limit = tonumber(limit) or LIMIT
  local entries = {}

  local function add(entry)
    entries[#entries + 1] = entry
    if #entries > limit then table.remove(entries, 1) end
  end

  -- remove(ids): drops the entries with those ids; returns the ids it held,
  -- oldest first.
  local function remove(ids)
    local wanted = {}
    for _, id in ipairs(ids or {}) do wanted[id] = true end
    local kept, removed = {}, {}
    for _, entry in ipairs(entries) do
      if wanted[entry.id] then removed[#removed + 1] = entry.id else kept[#kept + 1] = entry end
    end
    entries = kept
    return removed
  end

  local function list()
    local copy = {}
    for index, entry in ipairs(entries) do copy[index] = entry end
    return copy
  end

  local function size() return #entries end

  return { add = add, remove = remove, list = list, size = size }
end

-- secretPrompt(line): true for a password prompt ("Password:", "Enter your
-- password: "), after which the typed command must not be echoed or kept.
local function secretPrompt(line)
  return type(line) == "string" and line:lower():find("password%s*:%s*$") ~= nil
end

return { new = new, secretPrompt = secretPrompt, LIMIT = LIMIT }
