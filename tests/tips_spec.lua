-- UI-11: every interactive control in a widget (src/adapters/ui/*.lua) has a
-- hover tip, drawn by the kit's LotjTip.
-- A control is a <button>, <input> (not hidden), <select>, <textarea> or <a>
-- tag in the markup or in a script string, or a createElement of one of those.
-- It has a tip when its tag carries title=, data-tip, data-t-tip or
-- data-t-title, or (for a createElement) one of the next 12 lines sets its
-- title or data-tip. A control whose tip is set elsewhere carries the marker
-- tip-ok on its line.
-- The baseline (tests/tips-baseline.txt) is a ratchet: a widget may only go
-- down. `lua tests/tips_spec.lua --update` rewrites it (never up);
-- `lua tests/tips_spec.lua --list` prints every control without a tip.
local BASELINE = "tests/tips-baseline.txt"
local update = arg and arg[1] == "--update"
local listAll = arg and arg[1] == "--list"

local function read(path)
  local handle = assert(io.open(path, "rb"))
  local text = handle:read("*a")
  handle:close()
  return text
end

local function list(command)
  local pipe = assert(io.popen(command))
  local out = {}
  for line in pipe:lines() do out[#out + 1] = line end
  pipe:close()
  return out
end

local TIPPED = { "title=", "data%-tip", "data%-t%-tip", "data%-t%-title", "tip%-ok" }
local SETS_TIP = { "%.title%s*=", "setAttribute%(%s*[\"']title", "setAttribute%(%s*[\"']data%-tip",
  "setAttribute%(%s*[\"']data%-t%-tip", "dataset%.tip", "data%-tip", "data%-t%-tip", "tip%-ok" }

local function any(text, patterns)
  for _, pattern in ipairs(patterns) do
    if text:find(pattern) then return true end
  end
  return false
end

-- scan(path): "path:line <tag ...>" for each control without a tip. A tag may
-- run over several lines; its line is where it starts.
local function scan(path)
  local source = read(path)
  local lines, starts = {}, {}
  local at = 1
  for line in (source .. "\n"):gmatch("([^\n]*)\n") do
    lines[#lines + 1] = line
    starts[#starts + 1] = at
    at = at + #line + 1
  end
  local function lineAt(position)
    local low, high = 1, #starts
    while low < high do
      local mid = math.floor((low + high + 1) / 2)
      if starts[mid] <= position then low = mid else high = mid - 1 end
    end
    return low
  end
  local found = {}
  for position, tag in source:gmatch("()<(%a+[^<>]*)>") do
    local name = tag:match("^(%a+)"):lower()
    local control = name == "button" or name == "select" or name == "textarea" or name == "a"
      or (name == "input" and not tag:find("type=[\"']?hidden"))
    if control and not any(tag, TIPPED) then
      local number = lineAt(position)
      if not lines[number]:find("tip-ok", 1, true) then
        found[#found + 1] = ("%s:%d <%s"):format(path, number, (tag:gsub("%s+", " ")):sub(1, 60))
      end
    end
  end
  for number, line in ipairs(lines) do
    local made = line:match("createElement%(%s*[\"'](%a+)[\"']")
    if made and (made == "button" or made == "input" or made == "select" or made == "textarea" or made == "a") then
      local tipped = false
      for ahead = number, math.min(#lines, number + 12) do
        if any(lines[ahead], SETS_TIP) then tipped = true break end
      end
      if not tipped then found[#found + 1] = ("%s:%d createElement(%q)"):format(path, number, made) end
    end
  end
  return found
end

local baseline = {}
local handle = io.open(BASELINE, "rb")
if handle then
  for line in handle:lines() do
    local count, path = line:match("^(%d+)%s+(%S+)")
    if path then baseline[path] = tonumber(count) end
  end
  handle:close()
end

local failures, counts, total, all = {}, {}, 0, {}
for _, path in ipairs(list("git ls-files -- src/adapters/ui")) do
  if path:match("%.lua$") then
    local found = scan(path)
    counts[path] = #found
    total = total + #found
    for _, item in ipairs(found) do all[#all + 1] = item end
    local allowed = baseline[path] or 0
    if #found > allowed then
      failures[#failures + 1] = ("%s: %d controls without a tip (baseline %d)"):format(path, #found, allowed)
      for _, item in ipairs(found) do failures[#failures + 1] = "  " .. item end
    end
  end
end

if listAll then print(table.concat(all, "\n")) end

if update then
  local paths = {}
  for path, count in pairs(counts) do if count > 0 then paths[#paths + 1] = path end end
  table.sort(paths)
  local out = assert(io.open(BASELINE, "wb"))
  for _, path in ipairs(paths) do
    out:write(("%d %s\n"):format(math.min(counts[path], baseline[path] or counts[path]), path))
  end
  out:close()
end

assert(#failures == 0, "controls without a hover tip (give them data-t-tip, see tests/tips_spec.lua):\n"
  .. table.concat(failures, "\n"))
print(("PASS: no new control without a hover tip (%d left in the UI-11 baseline)"):format(total))

do
  -- The kit's pages, localize() and the scroll bundle all carry LotjTip.
  local load_env = dofile("tests/support/load_env.lua")
  local kit = load_env("src/adapters/ui/lotj-ui-kit.lua", setmetatable({}, { __index = _G }))()
  assert(kit.page({ body = "" }):find("var LotjTip", 1, true), "kit pages carry LotjTip")
  assert(kit.localize("<html><body></body></html>"):find("var LotjTip", 1, true), "localize() carries LotjTip")
  assert(kit.scroll.script:find("var LotjTip", 1, true), "the scroll bundle carries LotjTip")
  print("PASS: kit pages, localize() and the scroll bundle carry LotjTip")
end
