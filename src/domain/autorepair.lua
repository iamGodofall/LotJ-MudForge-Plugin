-- Autorepair rules (UTIL-04): LotJCommunity Autorepair 2.0. Pure.
-- Each item on the list is removed, repaired with `repairarmor` (HELP
-- REPAIRARMOR: a sewing kit, armor or containers; weapons are not covered)
-- and worn again once the next one starts. Upstream re-holds the item with
-- `hold`; armor goes back on with `wear` (HELP WEAR HOLD WIELD). `remove`
-- comes from the upstream script (no help topic of its own).

-- The answers that end one repair (upstream trigger AutoRepair.next).
local DONE = {
  ["You need a toolkit to repair the shield with."] = true,
  ["You finish your work and hold up the fully repaired armor."] = true,
  ["You don't have that item!"] = true,
  ["It doesn't look very damaged at all!"] = true,
  ["You finish your work and hold up the fully repaired container."] = true,
  ["You finish your work and hold up the fully repaired shield."] = true,
}

local function done(line)
  return type(line) == "string" and DONE[(line:gsub("^%s+", ""):gsub("%s+$", ""))] == true
end

-- quote(name): a name with spaces goes in single quotes (LotJ's argument rule).
local function quote(name)
  if name:find("%s") then return "'" .. name .. "'" end
  return name
end

-- step(previous, item): the commands that start repairing `item` after
-- `previous` (nil at the start); with no item, only `previous` goes back on.
local function step(previous, item)
  local out = {}
  if item then out[#out + 1] = "remove " .. quote(item) end
  if previous then out[#out + 1] = "wear " .. quote(previous) end
  if item then out[#out + 1] = "repairarmor " .. quote(item) end
  return out
end

return { done = done, quote = quote, step = step }
