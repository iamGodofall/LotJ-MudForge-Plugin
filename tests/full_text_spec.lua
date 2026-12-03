-- UI-07: anything shortened with an ellipsis shows its full text on hover.
-- 1. Every widget (src/adapters/ui/*.lua) with a truncating CSS rule
--    (text-overflow:ellipsis or line-clamp) builds its page through the kit
--    (window/page, localize or the scroll bundle), and every one of those
--    carries LotjFull, which gives a cut box its full text as its title.
-- 2. No widget shortens text in code (slice/substring/sub followed by "…" or
--    "...") unless that line also sets a title.
local load_env = dofile("tests/support/load_env.lua")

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

-- carriers: how a widget file gets the kit's scripts.
local CARRIERS = { "kit%.window", "%.page%(", "localize", "scroll%.script", "kit%.scroll" }
local function carried(source)
  for _, pattern in ipairs(CARRIERS) do
    if source:find(pattern) then return true end
  end
  return false
end

local CUTS = { "text%-overflow%s*:%s*ellipsis", "line%-clamp%s*:" }
local SHORTEN = { "slice%(", "substring%(", "substr%(", ":sub%(1," }
local ELLIPSIS = { '"…"', '"%.%.%."', "'…'", "'%.%.%.'" }

local function any(text, patterns)
  for _, pattern in ipairs(patterns) do
    if text:find(pattern) then return true end
  end
  return false
end

local cut, missing, shortened = {}, {}, {}
for _, path in ipairs(list("git ls-files -- src/adapters/ui")) do
  if path:match("%.lua$") then
    local source = read(path)
    if any(source, CUTS) then
      cut[#cut + 1] = path
      if not carried(source) then missing[#missing + 1] = path end
    end
    local number = 0
    for line in (source .. "\n"):gmatch("([^\n]*)\n") do
      number = number + 1
      if any(line, SHORTEN) and any(line, ELLIPSIS) and not line:find("title") then
        shortened[#shortened + 1] = path .. ":" .. number
      end
    end
  end
end

assert(#cut > 0, "the scan finds the widgets' truncating rules")
assert(#missing == 0, "truncating widgets without the kit's full-text script: " .. table.concat(missing, ", "))
assert(#shortened == 0, "text shortened in code without a title: " .. table.concat(shortened, ", "))
print("PASS: " .. #cut .. " widgets with truncating rules all carry the kit's full-text script")

do
  local kit = load_env("src/adapters/ui/lotj-ui-kit.lua", setmetatable({}, { __index = _G }))()
  assert(kit.page({ body = "" }):find("var LotjFull", 1, true), "kit pages carry LotjFull")
  assert(kit.localize("<html><body></body></html>"):find("var LotjFull", 1, true), "localize() carries LotjFull")
  assert(kit.scroll.script:find("var LotjFull", 1, true), "the scroll bundle carries LotjFull")
  print("PASS: kit pages, localize() and the scroll bundle carry LotjFull")
end
