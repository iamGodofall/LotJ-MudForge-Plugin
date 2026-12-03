-- HAIL screen use case (ROOM-06): a bare `hail`, from the deck's HAIL key or
-- typed, opens its own screen with the destinations; the answer's lines
-- leave the RP LOG. Clicking a place sends `hail <place>` and closes it.
-- ports: rules (src/domain/hail.lua), send(command) -> bool, publish(view),
-- isPrompt(line) -> bool, schedule(ms, fn) -> cancel function or nil.
local MAX_LINES, WINDOW_MS = 60, 2500

local function new(ports)
  local rules = ports.rules
  local open, loading, found, capture = false, false, { places = {}, notes = {} }, nil
  local api = {}

  local function view()
    return { open = open, loading = loading, places = found.places, notes = found.notes }
  end
  local function publish() ports.publish(view()) end

  local function finish()
    local done = capture
    if not done then return end
    capture = nil
    if done.cancel then done.cancel() end
    found = rules.parse(done.lines, ports.isPrompt)
    loading = false
    publish()
  end

  local function start()
    if capture and capture.cancel then capture.cancel() end
    capture = { lines = {} }
    open, loading = true, true
    capture.cancel = ports.schedule and ports.schedule(WINDOW_MS, finish) or nil
    publish()
  end

  -- command(text): a command was sent; a bare hail opens the screen.
  function api.command(text)
    if not rules.isList(text) then return false end
    start()
    return true
  end

  -- open(): REFRESH, or the screen opened without a hail sent yet.
  function api.open()
    if not ports.send("hail") then return false end
    start()
    return true
  end

  function api.close() open = false; publish() end

  -- go(index): hail to the index-th place.
  function api.go(index)
    local command = rules.command(found.places[tonumber(index) or 0])
    if not command or not ports.send(command) then return false end
    api.close()
    return true
  end

  -- line(text) -> true when the line belongs to the hail answer (keep it off the RP LOG).
  function api.line(text)
    if not capture or type(text) ~= "string" then return false end
    if ports.isPrompt and ports.isPrompt(text) then finish(); return false end
    -- The live boxed list has no closing line: its first other line ends it.
    local boxed = rules.boxed(text)
    if capture.boxed and not boxed then finish(); return false end
    capture.boxed = capture.boxed or boxed
    local lines = capture.lines
    lines[#lines + 1] = text
    if #lines >= MAX_LINES then finish() end
    return true
  end

  api.view = view
  return api
end

return { new = new }
