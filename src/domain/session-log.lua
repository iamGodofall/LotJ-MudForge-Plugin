-- Daily session log (UTIL-08): the file of the day and the text of one entry.
-- Pure: the caller passes date(format) (os.date for the current time).
-- Upstream lotj-mudlet-ui src/timers/log/log.lua restarts Mudlet's log at
-- midnight; here the day is in the file name.

local function fileName(date)
  return "lotj-log-" .. date("%Y-%m-%d") .. ".txt"
end

local function entry(date, line)
  return "[" .. date("%H:%M:%S") .. "] " .. tostring(line):gsub("[\r\n]+", " ") .. "\n"
end

return { fileName = fileName, entry = entry }
