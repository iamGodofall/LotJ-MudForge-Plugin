-- I18N-04: what a pt-BR player writes in a free-text command (say, tell, ooc,
-- emote...) goes to the game in English. The RP LOG page translates the text on
-- the device (src/adapters/ui/lotj-terminal.lua, LotjTranslate); the answers go
-- out in the order they were typed, each noted "→ say Hello" in the RP LOG.
-- The command word and a tell's target are never translated. A failed
-- translation sends nothing; with no translator on the device the text goes as
-- written, with a notice. "\" before a line sends it as typed. dry(line)
-- translates without sending: the RP LOG notes what would go to the game.
--
-- ports:
--   speech(line) -> { command, target, text } | nil   (src/domain/pt-commands.lua)
--   ask(id, text, command) -> true when an RP LOG page took the request
--   send(line)                                          the line to the game
--   note(text)                                          a plugin line in the RP LOG
--   schedule(ms, fn)                                    optional: the timeout
--   t(key, vars, default)                               optional (I18N-02)
local TIMEOUT_MS = 8000

local function new(ports)
  local queue, last = {}, 0
  local function say(key, default, vars)
    if ports.t then return ports.t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring((vars or {})[name]) end))
  end
  local function line(entry, text)
    local parts = { entry.command }
    if entry.target ~= "" then parts[#parts + 1] = entry.target end
    parts[#parts + 1] = text
    return table.concat(parts, " ")
  end
  local function flush()
    while queue[1] and queue[1].done do
      local entry = table.remove(queue, 1)
      if entry.dry then
        local out = entry.english and line(entry, entry.english) or nil
        ports.note(out and say("tr.dry", "Test, not sent: → %{line}", { line = out })
          or say("tr.dry.failed", "Test, not sent: the translator answered %{reason}.", { reason = entry.error }))
      elseif entry.english then
        local out = line(entry, entry.english)
        ports.send(out)
        ports.note(say("tr.sent", "→ %{line}", { line = out }))
      elseif entry.error == "unavailable" then
        local out = line(entry, entry.text)
        ports.send(out)
        ports.note(say("tr.unavailable", "No translator on this device: sent as written. → %{line}", { line = out }))
      else
        local reason = entry.error == "timeout" and "timeout" or entry.error == "download" and "download" or "failed"
        ports.note(say("tr.failed." .. reason, "Not sent: the translation failed. Type \\%{line} to send it as written.",
          { line = line(entry, entry.text) }))
      end
    end
  end
  -- answer(data): the page's { id, text } or { id, error }; false when the id
  -- is not waiting (already answered, or timed out).
  local function answer(data)
    if type(data) ~= "table" then return false end
    local entry
    for _, each in ipairs(queue) do
      if each.id == data.id and not each.done then entry = each end
    end
    if not entry then return false end
    entry.done = true
    if type(data.text) == "string" and data.text:match("%S") then
      entry.english = data.text
    else
      entry.error = type(data.error) == "string" and data.error or "failed"
    end
    flush()
    return true
  end
  -- take(line): true when the line was the translation's to send (or "\" raw).
  local function take(command, dry)
    if type(command) ~= "string" then return false end
    if not dry and command:sub(1, 1) == "\\" then
      ports.send(command:sub(2))
      return true
    end
    local entry = ports.speech(command)
    if not entry then return false end
    last = last + 1
    entry.id, entry.dry = last, dry == true
    queue[#queue + 1] = entry
    if not ports.ask(entry.id, entry.text, entry.command) then
      answer({ id = entry.id, error = "unavailable" })
    elseif ports.schedule then
      local id = entry.id
      ports.schedule(TIMEOUT_MS, function() answer({ id = id, error = "timeout" }) end)
    end
    return true
  end
  -- dry(line): a free-text line (plain text is a say) translated, never sent.
  local function dry(command)
    if type(command) ~= "string" or not command:match("%S") then return false end
    command = command:gsub("^%s*\\", "") -- a test never sends raw: "\say Oi" is tested as "say Oi"
    return take(command, true) or take("say " .. command, true)
  end
  return { take = take, dry = dry, answer = answer, waiting = function() return #queue end }
end

return { new = new, TIMEOUT_MS = TIMEOUT_MS }
