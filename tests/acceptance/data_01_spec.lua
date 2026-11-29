-- DATA-01 acceptance: the Datapad first delivery (docs/datapad-holocron.md).
-- 1. Data origin: every section action builds a command that matches a syntax
--    line of HELP DATAMEM or HELP DATASTAT in docs/reference/lotj-commands.json.
-- 2. Flow: the widget shows one tab and one panel per domain section, in order,
--    and every action key in a panel belongs to that section.
-- 3. Navigation: open from the command and from the console, step and pick
--    slots inside 1..999, a bad slot keeps the current one, DOCK and OFF hide it.
-- Still to check in MudForge: game replies to each datamem command.
local fake_host = dofile("tests/support/fake_host.lua")
local datapad = dofile("src/domain/datapad.lua")

local function read(path)
  local file = assert(io.open(path, "rb"))
  local text = file:read("*a")
  file:close()
  return text
end

-- Syntax lines of one help topic, read from the metadata file (no JSON parser in Lua 5.1).
local function syntax(topic)
  local reference = read("docs/reference/lotj-commands.json")
  local start = assert(reference:find('"topic": "' .. topic .. '"', 1, true), "topic " .. topic)
  local block = reference:match('"syntax": %[(.-)%]', start)
  local lines = {}
  for line in block:gmatch('"(.-)"') do lines[#lines + 1] = line end
  return lines
end

-- "datamem show <#> <target>" -> "^datamem show %d+ .+$"
local function pattern(line)
  local escaped = line:gsub("<#>", "\1"):gsub("<[^>]+>", "\2"):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
  return "^" .. escaped:gsub("\1", "%%d+"):gsub("\2", ".+") .. "$"
end

local patterns = {}
for _, topic in ipairs({ "DATAMEM", "DATASTAT" }) do
  for _, line in ipairs(syntax(topic)) do
    patterns[#patterns + 1] = pattern(line)
    -- "<amount or 1 if blank>" means the amount may be left out.
    if line:find("if blank", 1, true) then patterns[#patterns + 1] = pattern(line:gsub(" <[^>]+>$", "")) end
  end
end

local function fromHelp(command)
  for _, p in ipairs(patterns) do
    if command:match(p) then return true end
  end
  return false
end

local SAMPLE = { slot = 4, text = "Bay 2", target = "Varn", keyword = "disk", amount = 2 }

do -- 1. data origin
  local sections = assert(datapad.sections, "the domain lists the datapad sections")
  local seen = {}
  for _, section in ipairs(sections) do
    assert(type(section.id) == "string" and type(section.label) == "string" and #section.actions > 0, "section shape")
    for _, action in ipairs(section.actions) do
      local command = assert(datapad.command(action, SAMPLE), action .. " builds no command")
      assert(fromHelp(command), action .. ": '" .. command .. "' is not in HELP DATAMEM/DATASTAT")
      assert(not seen[action], action .. " is listed twice")
      seen[action] = true
    end
    assert(section.help == "DATAMEM" or section.help == "DATASTAT", section.id .. " names its help topic")
  end
  local count = 0
  for _ in pairs(seen) do count = count + 1 end
  assert(count == 16, "every datapad action has a section, got " .. count)
  print("PASS: DATA-01 every section action is a HELP DATAMEM/DATASTAT syntax line")
end

do -- 2. flow: tabs and panels follow the domain sections
  local widget = read("src/adapters/ui/lotj-datapad.lua")
  local body = widget:match("local BODY = %[==%[(.-)%]==%]")
  local tabs = {}
  for id in body:gmatch('data%-tab="([%w]+)"') do tabs[#tabs + 1] = id end
  assert(#tabs == #datapad.sections, "one tab per section")
  for index, section in ipairs(datapad.sections) do
    assert(tabs[index] == section.id, "tab " .. index .. " is " .. section.id)
    local panel = assert(body:match('<section data%-panel="' .. section.id .. '"(.-)</section>'), section.id .. " panel")
    local allowed = {}
    for _, action in ipairs(section.actions) do allowed[action] = true end
    for action in panel:gmatch('data%-act="([%w]+)"') do
      assert(allowed[action], section.id .. " panel has a key for " .. action .. " outside its section")
      allowed[action] = nil
    end
    assert(next(allowed) == nil, section.id .. " panel misses a key for " .. tostring(next(allowed)))
  end
  print("PASS: DATA-01 one tab and one panel per section, keys match the domain")
end

do -- 3. navigation
  local host = fake_host.new()
  host.loadPlugin()
  local window = host.widgets["lotj-datapad"]
  assert(window.visible == false, "starts hidden")
  host.commands["lotj-datapad"]()
  assert(window.visible == true, "lotj-datapad opens it")
  host.post("lotj-datapad", "ready", {})
  assert(host.last("lotj-datapad", "slot").slot == 1)
  host.post("lotj-datapad", "step", { delta = -1 })
  assert(host.last("lotj-datapad", "slot").slot == 1, "PREV stops at slot 1")
  host.post("lotj-datapad", "select", { slot = "999" })
  host.post("lotj-datapad", "step", { delta = 1 })
  assert(host.last("lotj-datapad", "slot").slot == 999, "NEXT stops at slot 999")
  host.post("lotj-datapad", "select", { slot = "abc" })
  assert(host.last("lotj-datapad", "slot").slot == 999, "a bad slot keeps the current one")
  host.post("lotj-datapad", "command", { action = "view", args = {} })
  assert(host.sends[#host.sends] == "datamem view 999")
  host.post("lotj-datapad", "window", { action = "off" })
  assert(window.visible == false, "OFF hides it")
  host.post("lotj-station-console", "device", {})
  assert(window.visible == true, "ABRIR DATAPAD on the console opens it again")
  host.post("lotj-datapad", "window", { action = "dock" })
  assert(window.visible == false, "DOCK hides it")
  print("PASS: DATA-01 open, slot navigation and window keys")
end
