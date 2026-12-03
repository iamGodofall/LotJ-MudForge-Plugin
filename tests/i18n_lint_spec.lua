-- I18N-01 lint: no user-visible English hard-coded in a widget
-- (src/adapters/ui/*.lua) outside the locale tables (src/domain/locale-*.lua).
-- It flags, in the widget's markup, text between tags and aria-label, title,
-- placeholder and alt values; in its script, text written to textContent,
-- innerText, innerHTML, title or placeholder, set as an aria-label, title or
-- placeholder, or a literal with a capitalised word and a space ("START →");
-- in its Lua, title = "...", label = "..." and registerCommand descriptions.
-- Text with no two letters in a row (✕, →, 1/1) is not English. A line that
-- must stay as written (a game command, a brand) carries the marker i18n-ok.
-- The baseline (tests/i18n-lint-baseline.txt) is a ratchet: a widget may only
-- go down until I18N-02 empties it. `lua tests/i18n_lint_spec.lua --update`
-- rewrites it (never up).

local BASELINE = "tests/i18n-lint-baseline.txt"
local update = arg and arg[1] == "--update"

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

local function words(text)
  return text:find("%a%a") ~= nil
end

-- lineOf(source, position): 1-based line of a byte offset.
local function lineOf(source, position)
  local _, count = source:sub(1, position):gsub("\n", "")
  return count + 1
end

local function scan(path)
  local source = read(path)
  local lines = {}
  for line in (source .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
  local found = {}
  local function flag(position, text)
    local number = lineOf(source, position)
    if lines[number] and lines[number]:find("i18n-ok", 1, true) then return end
    found[#found + 1] = ("%s:%d: %s"):format(path, number, text)
  end

  -- Long strings: markup (with <script> blocks inside) or CSS.
  local position = 1
  while true do
    local open, level, after = source:match("()%[(=*)%[()", position)
    if not open then break end
    local close = source:find("]" .. level .. "]", after, true)
    if not close then break end
    local body = source:sub(after, close - 1)
    local isCss = source:sub(math.max(1, open - 40), open):match("CSS%s*=%s*$")
      or body:match("^%s*[%*%.#@:%w%-]+[^<]-{") and not body:find("<%a")
    if not isCss and body:find("<%a") or body:find("textContent") then
      -- Markup outside scripts and styles.
      local markup = body:gsub("<script>.-</script>", function(s) return (s:gsub("[^\n]", " ")) end)
        :gsub("<style>.-</style>", function(s) return (s:gsub("[^\n]", " ")) end)
      for at, text in markup:gmatch(">()([^<>]+)<") do
        if words(text) and not text:match("^%s*$") then flag(after + at - 1, (text:gsub("%s+", " "))) end
      end
      for at, attr, value in markup:gmatch("()%s(aria%-label)=\"([^\"]*)\"") do
        if words(value) then flag(after + at - 1, attr .. "=" .. value) end
      end
      for _, attr in ipairs({ "title", "placeholder", "alt" }) do
        for at, value in markup:gmatch("()%s" .. attr .. "=\"([^\"]*)\"") do
          if words(value) then flag(after + at - 1, attr .. "=" .. value) end
        end
      end
      -- Scripts.
      for scriptAt, script in body:gmatch("<script>()(.-)</script>") do
        local base = after + scriptAt - 2
        local seen = {}
        local function js(at, value)
          if words(value) and not seen[at] then seen[at] = true; flag(base + at, value) end
        end
        for at, value in script:gmatch("%.textContent%s*=%s*()[\"']([^\"']*)[\"']") do js(at, value) end
        for _, prop in ipairs({ "innerText", "innerHTML", "title", "placeholder" }) do
          for at, value in script:gmatch("%." .. prop .. "%s*=%s*()[\"']([^\"']*)[\"']") do js(at, value) end
        end
        for at, attr, value in script:gmatch("setAttribute%(%s*[\"']([%w%-]+)[\"']%s*,%s*()[\"']([^\"']*)[\"']") do
          if attr == "aria-label" or attr == "title" or attr == "placeholder" or attr == "alt" then js(at, value) end
        end
        for at, value in script:gmatch("()\"([^\"\n]*)\"") do
          if value:find("%u%a") and value:find(" ") and not value:find("[%[%]=+(){};]") then js(at, value) end
        end
        for at, value in script:gmatch("()'([^'\n]*)'") do
          if value:find("%u%a") and value:find(" ") and not value:find("[%[%]=<>+(){};]") then js(at, value) end
        end
      end
    end
    position = close + #level + 2
  end

  -- Lua: window titles, dock labels, command descriptions.
  local code = source:gsub("(%[(=*)%[.-%]%2%])", function(s) return (s:gsub("[^\n]", " ")) end)
  for at, value in code:gmatch("%f[%w%-]title%s*=%s*()\"([^\"]*)\"") do if words(value) then flag(at, "title=" .. value) end end
  for at, value in code:gmatch("%f[%w%-]label%s*=%s*()\"([^\"]*)\"") do if words(value) then flag(at, "label=" .. value) end end
  for at, args in code:gmatch("()registerCommand(%b())") do
    local description = args:match(",%s*\"([^\"]*)\"%s*%)$")
    if description and words(description) then flag(at, "command: " .. description) end
  end
  return found
end

-- The lint on a sample: each FLAG text is found, and nothing else.
do
  local found = scan("tests/fixtures/i18n-lint-sample.txt")
  local flagged = {}
  for _, item in ipairs(found) do
    local word = assert(item:match("FLAG (%a+)"), "sample: flagged " .. item)
    flagged[#flagged + 1] = word:lower()
  end
  table.sort(flagged)
  assert(table.concat(flagged, " ") == "eight five four nine one seven six three two", table.concat(flagged, " "))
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

local failures, counts, total = {}, {}, 0
for _, path in ipairs(list("git ls-files -- src/adapters/ui")) do
  if path:match("%.lua$") then
    local found = scan(path)
    counts[path] = #found
    total = total + #found
    local allowed = baseline[path] or 0
    if #found > allowed then
      failures[#failures + 1] = ("%s: %d hard-coded English texts (baseline %d)"):format(path, #found, allowed)
      for _, item in ipairs(found) do failures[#failures + 1] = "  " .. item end
    end
  end
end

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

assert(#failures == 0, "user-visible English outside the locale tables (move it to src/domain/locale-en.lua):\n"
  .. table.concat(failures, "\n"))
print(("PASS: no new hard-coded English in the widgets (%d left in the I18N-02 baseline)"):format(total))
