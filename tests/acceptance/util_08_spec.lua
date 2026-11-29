-- UTIL-08 acceptance: with session_log on, game lines go to one plugin file
-- per day (appendPluginFile, per world); off by default and switchable.
local fake_host = dofile("tests/support/fake_host.lua")

local function printed(host, text)
  for _, call in ipairs(host.calls) do
    if call[1] == "print" and call[2] == text then return true end
  end
end

local host = fake_host.new()
host.loadPlugin()
local today = "lotj-log-" .. os.date("%Y-%m-%d") .. ".txt"
host.line("You enter the cantina.")
assert(next(host.files) == nil, "off by default")
host.commands["lotj-log"]("")
assert(printed(host, "LOTJ log · log desligado · lotj-set session_log on liga"))

host.commands["lotj-set"]("session_log on")
host.line("You enter the cantina.")
host.line("A droid beeps.")
local text = assert(host.files[today], "the file of the day")
assert(select(2, text:gsub("\n", "")) == 2 and text:find("^%[%d%d:%d%d:%d%d%] You enter the cantina%.\n"))
for _, call in ipairs(host.calls) do
  if call[1] == "appendPluginFile" then assert(call[4] == nil, "per world, never global") end
end
host.commands["lotj-log"]("")
assert(printed(host, "LOTJ log · log ligado · hoje: " .. today .. " (2 linhas)"))

host.commands["lotj-set"]("session_log off")
host.line("Not logged.")
assert(select(2, host.files[today]:gsub("\n", "")) == 2, "switched off")
assert(#host.sends == 0)

local failing = fake_host.new({ appendFails = true, tables = { ["lotj-settings"] = { session_log = true } } })
failing.loadPlugin()
failing.line("one")
failing.line("two")
local warnings = 0
for _, call in ipairs(failing.calls) do
  if call[1] == "print" and call[2] == "LOTJ log · não salvo: o log do dia não pôde ser gravado" then warnings = warnings + 1 end
end
assert(warnings == 1, "a failed write is reported once")
print("PASS: UTIL-08 daily session log, one file per day, switchable")
