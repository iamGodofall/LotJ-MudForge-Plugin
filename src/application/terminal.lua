-- Own terminal use case: the game lines our console terminal shows instead of
-- MudForge's terminal (setting own_terminal).
--   reserve() -> id           an id for the next game line, taken before the
--                             "line" event so subscribers can name the line
--   line(raw, id?, clean?)    a shown game line (raw keeps its ANSI codes)
--   retract(ids) -> count     takes lines back (room description claimed
--                             after Room.Info); lines still in the batch never
--                             reach the page
--   ready()                   a page opened: the whole scrollback
--   submit(text, source?)     a typed command: echoed (unless secret) and run;
--                             source "ui": a key or button sent it (DECK-28):
--                             silent ones next to each other share one line
--   note(text)                a message from the plugin itself (kind "note")
--   echoed(count) -> { { id, text, sent } }: the last echoes, oldest first (lotj-debug echo)
--   command(name, args) -> true when it echoed: a plugin command ran; one the
--                             deck bar sent was echoed by submit, one typed in
--                             MudForge's own prompt is echoed here, so every
--                             command shows the same way (live 2026-12-03)
--   heard(clean)              DECK-29: every game line, the ones a subscriber
--                             hides too: the answer of the oldest command in
--                             flight until its prompt, then its outcome
--                             ({ event = "outcome", id, outcome, answer }, or
--                             on the echo itself while it is still in the batch)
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
--   outcome   optional src/domain/command-outcome.lua (DECK-29); without it
--             echoes get no outcome
--   isPrompt  isPrompt(clean) -> true for the game's prompt (with outcome)
--   verbose   optional verbose() -> true: every key command's answer shows
--             under it (setting ui_responses), lines kept off the RP LOG
--             too, and nothing collapses (DECK-28)
--   t         optional t(key, vars, default) for the plugin's own words
local BATCH_MS = 40
-- A command with no prompt after this long closes with what came (DECK-29).
local ANSWER_MS = 4000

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

  -- DECK-28: the last entry the RP LOG shows (prompts aside) and, per echo,
  -- the one before it: two silent key commands next to each other merge.
  local last, before = nil, {}
  local function queue(entry, prompt)
    if not prompt then
      if entry.kind == "echo" then before[entry.id] = last end
      last = entry.id
    end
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

  local waiting = {}
  local function line(raw, id, clean)
    local prompt = ports.isPrompt ~= nil and type(clean) == "string" and ports.isPrompt(clean)
    queue({ id = id or reserve(), text = raw }, prompt)
    if rules.secretPrompt(clean) then setSecret(true) end
    -- DECK-28: an answer line the RP LOG shows (the ones it does not are
    -- what ui_responses adds under a key command).
    local item = waiting[1]
    local heardLast = item and item.lines[#item.lines]
    if heardLast and heardLast == clean then item.shown[#item.lines] = true end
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
  local function note(text)
    if type(text) == "string" and text ~= "" then queue({ id = reserve(), text = text, kind = "note" }) end
  end
  local function echoes() return not ports.echo or ports.echo() end
  local function echo(text)
    local entry = { id = reserve(), text = text }
    entry.kind = "echo"
    queue(entry)
    return entry
  end

  -- DECK-29: the commands in flight, oldest first: { entry, prompts, lines, shown }.
  local rulesOut = ports.outcome
  local t = ports.t or function(_, _, default) return default end
  local function verbose() return ports.verbose ~= nil and ports.verbose() == true end
  -- DECK-28: the line silent key commands share, while nothing came after it.
  local group
  local function merge(entry)
    retract({ entry.id })
    last = group.id
    group.text = group.text .. " · " .. entry.text
    if not pendingIds[group.id] then ports.publish({ event = "echo", id = group.id, text = group.text }) end
  end
  local function settle(item, result)
    for index, other in ipairs(waiting) do
      if other == item then table.remove(waiting, index); break end
    end
    local entry = item.entry
    if entry.outcome then return end
    entry.outcome = result or rulesOut.classify(item.lines)
    entry.answer = rulesOut.answer(item.lines)
    local silent = entry.outcome == "ok" and entry.answer == ""
    if entry.ui and verbose() then
      local hidden = {}
      for index, text in ipairs(item.lines) do if not item.shown[index] then hidden[#hidden + 1] = text end end
      local answer = rulesOut.answer(hidden)
      note(answer ~= "" and t("term.ui.hidden", { answer = answer }, "↳ " .. answer)
        or t("term.ui.none", nil, "↳ no answer from the game"))
    elseif entry.ui and silent and group and before[entry.id] == group.id and last == entry.id then
      merge(entry)
      return
    end
    group = entry.ui and silent and not verbose() and entry or nil
    if not pendingIds[entry.id] then
      ports.publish({ event = "outcome", id = entry.id, outcome = entry.outcome, answer = entry.answer })
    end
  end
  local function await(entry, text)
    if not rulesOut then return nil end
    local item = { entry = entry, prompts = rulesOut.commands(text), lines = {}, shown = {} }
    waiting[#waiting + 1] = item
    ports.schedule(ANSWER_MS, function() settle(item) end)
    return item
  end
  local function heard(clean)
    local item = waiting[1]
    if not item or type(clean) ~= "string" then return end
    if ports.isPrompt and ports.isPrompt(clean) then
      item.prompts = item.prompts - 1
      if item.prompts <= 0 then settle(item) end
    else
      item.lines[#item.lines + 1] = clean
    end
  end

  local function submit(text, source)
    text = type(text) == "string" and text or ""
    if secret then
      setSecret(false)
    elseif text ~= "" and echoes() then
      local entry = echo(text)
      if source == "ui" then entry.ui = true end
      local item = await(entry, text)
      typed[#typed + 1] = { key = key(text:match("^%s*(%S*)%s*(.-)%s*$")), item = item }
      if #typed > TYPED then table.remove(typed, 1) end
    end
    ports.run(text)
  end

  local function command(name, args)
    local wanted = key(name, (tostring(args or ""):gsub("^%s+", "")))
    for index, entry in ipairs(typed) do
      if entry.key == wanted then
        table.remove(typed, index)
        -- A plugin command runs here: no prompt of the game answers it.
        if entry.item then settle(entry.item, "ok") end
        return false
      end
    end
    if secret or not echoes() then return false end
    args = tostring(args or ""):match("^%s*(.-)%s*$")
    local entry = echo("/" .. name .. (args ~= "" and (" " .. args) or ""))
    if rulesOut then entry.outcome, entry.answer = "ok", "" end
    return true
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
    command = command, echoed = echoed, heard = heard }
end

return { new = new, ANSWER_MS = ANSWER_MS }
