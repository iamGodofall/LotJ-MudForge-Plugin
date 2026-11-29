-- Daily session log names and lines (src/domain/session-log.lua, UTIL-08).
local log = dofile("src/domain/session-log.lua")
local function date(format) return ({ ["%Y-%m-%d"] = "2026-11-29", ["%H:%M:%S"] = "08:05:09" })[format] end
assert(log.fileName(date) == "lotj-log-2026-11-29.txt")
assert(log.entry(date, "You enter the cantina.") == "[08:05:09] You enter the cantina.\n")
assert(log.entry(date, "a\nb") == "[08:05:09] a b\n", "one line per entry")
assert(log.entry(date, 42) == "[08:05:09] 42\n")
print("PASS: one file per day, one timestamped line per entry")
