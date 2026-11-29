-- Clickable game lines (ONB-04): the command a datanet address, a changes
-- entry or a mail/note row should send. Pure: no host calls. Patterns follow
-- upstream lotj-mudlet-ui src/triggers/datanet-links and
-- src/triggers/extras/clickable_changes.lua / clickable_mail.lua.

-- The text before ":" that names a datanet: "two words", ';two words' or a word.
local function prefix(before)
  return before:match('"[^"]*"$') or before:match("';[^']*'$") or before:match("[%w_]*$")
end

-- scan(line): the commands for every datanet address and changes number in it.
local function scan(line)
  local commands = {}
  if type(line) ~= "string" then return commands end
  local start = 1
  while true do
    local at, path = line:match("():(/[%w_][%w_/]*)", start)
    if not at then break end
    path = path:match("^(.-)//") or path
    commands[#commands + 1] = "datanet " .. prefix(line:sub(1, at - 1)) .. ":" .. path
    start = at + 1
  end
  local number = line:match("^%( ? ? ?(%d+)%).+on.+by.+$") or line:match("[Cc]hanges%s*(%d+)")
  if number then commands[#commands + 1] = "changes " .. number end
  return commands
end

-- header(line): "mail read " after a mail list header (SENDER), "note read " after a board one (FROM).
local function header(line)
  if type(line) ~= "string" then return nil end
  local sender = line:match("^ID%s*|%s*(%u+)%s*|%s*%u+%s*|%s*SUBJECT%s*$")
  if sender == "SENDER" then return "mail read " end
  if sender == "FROM" then return "note read " end
  return nil
end

-- row(line, verb): the read command for a list row ("12 | Bob | Kira | Subject").
local function row(line, verb)
  local id = type(line) == "string" and line:match("^(%d+)%s*|%s*.-%s*|%s*.-%s*|%s*.+$")
  return id and verb .. id or nil
end

return { scan = scan, header = header, row = row }
