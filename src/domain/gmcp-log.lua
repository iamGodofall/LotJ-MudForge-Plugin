-- GMCP log (lotj-debug gmcp): per package, how many packets arrived and the
-- last one, so a player (or a live check) can see what the game sent: e.g.
-- whether Ship.Info is emptied on leaving a ship, or whether GMCP still
-- flows after a copyover. Pure.

local function show(value, depth)
  if type(value) ~= "table" then return type(value) == "string" and ("%q"):format(value) or tostring(value) end
  if depth > 3 then return "{…}" end
  local keys = {}
  for key in pairs(value) do keys[#keys + 1] = tostring(key) end
  table.sort(keys)
  local parts = {}
  for _, key in ipairs(keys) do
    local item = value[key]
    if item == nil then item = value[tonumber(key)] end
    parts[#parts + 1] = key .. "=" .. show(item, depth + 1)
  end
  return "{" .. table.concat(parts, " ") .. "}"
end

local function new(clock)
  local seen, order = {}, {}
  local log = {}

  -- seen(package, data): one packet arrived.
  function log.seen(package, data)
    local entry = seen[package]
    if not entry then
      entry = { count = 0 }
      seen[package], order[#order + 1] = entry, package
    end
    entry.count, entry.last, entry.at = entry.count + 1, data, clock and clock() or nil
  end

  -- lines(): one line per package, in arrival order of first packets.
  function log.lines()
    if #order == 0 then return { "no GMCP packet since the plugin loaded" } end
    local out = {}
    for _, package in ipairs(order) do
      local entry = seen[package]
      out[#out + 1] = ("%s ×%d%s: %s"):format(package, entry.count, entry.at and (" @" .. entry.at) or "", show(entry.last, 0))
    end
    return out
  end

  return log
end

return { new = new, show = show }
