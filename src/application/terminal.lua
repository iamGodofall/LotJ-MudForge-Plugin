-- Own terminal use case: the game lines our console terminal shows instead of
-- MudForge's terminal (setting own_terminal).
--   reserve() -> id           an id for the next game line, taken before the
--                             "line" event so subscribers can name the line
--   line(raw, id?, clean?)    a shown game line (raw keeps its ANSI codes)
--   retract(ids) -> count     takes lines back (room description claimed
--                             after Room.Info); lines still in the batch never
--                             reach the page
--   ready()                   a page opened: the whole scrollback
--   submit(text)              a typed command: echoed (unless secret) and run
--   note(text)                a message from the plugin itself (kind "note")
--   echoed(count) -> { { id, text, sent } }: the last echoes, oldest first (lotj-debug echo)
--   command(name, args) -> true when it echoed: a plugin command ran; one the
--                             deck bar sent was echoed by submit, one typed in
--                             MudForge's own prompt is echoed here, so every
--                             command shows the same way (live 2026-12-03)
-- ports:
--   rules     src/domain/terminal-buffer.lua
--   limit     scrollback cap (default rules.LIMIT)
--   publish   publish(message) to the page: { event = "lines", lines },
--             { event = "retract", ids }, { event = "reset", lines, secret },
--             { event = "secret", on }
--   schedule  schedule(ms, fn) -> true when fn will run later (batching)
--   run       run(command): the command as if typed (aliases, ";" stacking)
--   echo      optional echo() -> false while typed commands must not be
--             shown (before login: a password prompt the check missed)
local BATCH_MS = 40

local function new(ports)
  local rules = ports.rules
  local buffer = rules.new(ports.limit)
  local nextId, pending, pendingIds, scheduled, secret = 0, {}, {}, false, false
  -- The echo ids the page was sent (a batch or a scrollback), for echoed().
  local sent = {}

  local function reserve()
    nextId = nextId + 1
    return nextId
  end

  local function flush()
    scheduled = false
    if #pending == 0 then return end
    local lines = pending
    pending, pendingIds = {}, {}
    -- In id order: a command a subscriber sends in answer to a line is queued
    -- before that line (which is queued once every subscriber has seen it).
    table.sort(lines, function(a, b) return a.id < b.id end)
    for _, entry in ipairs(lines) do if entry.kind == "echo" then sent[entry.id] = true end end
    ports.publish({ event = "lines", lines = lines })
  end

  local function queue(entry)
    buffer.add(entry)
    pending[#pending + 1] = entry
    pendingIds[entry.id] = true
    if scheduled then return end
    scheduled = true
    if not ports.schedule(BATCH_MS, flush) then flush() end
  end

  local function setSecret(on)
    secret = on
    ports.publish({ event = "secret", on = on })
  end

  local function line(raw, id, clean)
    queue({ id = id or reserve(), text = raw })
    if rules.secretPrompt(clean) then setSecret(true) end
  end

  local function retract(ids)
    local removed = buffer.remove(ids)
    local shown, kept = {}, {}
    for _, id in ipairs(removed) do
      if not pendingIds[id] then shown[#shown + 1] = id end
      pendingIds[id] = nil
    end
    for _, entry in ipairs(pending) do
      if pendingIds[entry.id] then kept[#kept + 1] = entry end
    end
    pending = kept
    if #shown > 0 then ports.publish({ event = "retract", ids = shown }) end
    return #removed
  end

  local function ready()
    pending, pendingIds = {}, {}
    local lines = buffer.list()
    for _, entry in ipairs(lines) do if entry.kind == "echo" then sent[entry.id] = true end end
    ports.publish({ event = "reset", lines = lines, secret = secret })
  end

  -- The commands submit echoed, as "<name> <args>" (lower-case name, single
  -- spaces), until their plugin command runs; the last TYPED are kept.
  local TYPED, typed = 20, {}
  local function key(name, args)
    return (tostring(name):gsub("^/", ""):lower() .. " " .. tostring(args or "")):gsub("%s+", " "):gsub("%s+$", "")
  end
  local function echoes() return not ports.echo or ports.echo() end
  local function echo(text)
    local entry = { id = reserve(), text = text }
    entry.kind = "echo"
    queue(entry)
  end

  local function submit(text)
    text = type(text) == "string" and text or ""
    if secret then
      setSecret(false)
    elseif text ~= "" and echoes() then
      echo(text)
      typed[#typed + 1] = key(text:match("^%s*(%S*)%s*(.-)%s*$"))
      if #typed > TYPED then table.remove(typed, 1) end
    end
    ports.run(text)
  end

  local function command(name, args)
    local wanted = key(name, (tostring(args or ""):gsub("^%s+", "")))
    for index, entry in ipairs(typed) do
      if entry == wanted then table.remove(typed, index); return false end
    end
    if secret or not echoes() then return false end
    args = tostring(args or ""):match("^%s*(.-)%s*$")
    echo("/" .. name .. (args ~= "" and (" " .. args) or ""))
    return true
  end

  local function note(text)
    if type(text) == "string" and text ~= "" then queue({ id = reserve(), text = text, kind = "note" }) end
  end

  -- echoed(count): the last count echoes the scrollback holds, oldest first,
  -- as { id, text, sent } (sent: in a batch or scrollback posted to the page),
  -- so `lotj-debug echo` tells an echo Lua lost from one the page lost.
  local function echoed(count)
    local out, lines = {}, buffer.list()
    for index = #lines, 1, -1 do
      if #out >= count then break end
      local entry = lines[index]
      if entry.kind == "echo" then table.insert(out, 1, { id = entry.id, text = entry.text, sent = sent[entry.id] == true }) end
    end
    return out
  end

  return { reserve = reserve, line = line, retract = retract, ready = ready, submit = submit, note = note,
    command = command, echoed = echoed }
end

return { new = new }
