-- UI-17 live fix (2026-12-04): with the world disconnected, MudForge warned
-- "PLUGIN WARNING · LOTJ Companion · addTimer did nothing · not connected to the
-- server". The deck page tells Lua at load that the translator is unavailable
-- (term.trState); the note went to the RP LOG's 40 ms batch, an addTimer.
-- Offline the plugin starts no timer: the batch flushes at once.
local fake_host = dofile("tests/support/fake_host.lua")
local D = "lotj-deck"

local function timerCalls(host)
  local n = 0
  for _, call in ipairs(host.calls) do if call[1] == "addTimer" then n = n + 1 end end
  return n
end

do
  local host = fake_host.new({ connected = false })
  host.loadPlugin()
  host.post(D, "term.ready", {})
  host.post(D, "term.trState", { state = "unavailable" })
  host.commands["lotj-layout"]()
  assert(timerCalls(host) == 0, "no addTimer while disconnected: " .. timerCalls(host))
  assert(#host.warnings == 0, "no 'addTimer did nothing' warning")
  local lines = host.last(D, "term.lines")
  assert(lines, "the note still reaches the RP LOG, flushed at once")

  -- Connected: the RP LOG batches its lines again.
  host.session.connected = true
  host.env.onConnect(host.session.id)
  host.commands["lotj-layout"]()
  assert(timerCalls(host) >= 1, "connected: the batch timer starts")
  assert(#host.warnings == 0)
  print("PASS: no addTimer while disconnected (no MudForge warning); it starts once connected")
end
