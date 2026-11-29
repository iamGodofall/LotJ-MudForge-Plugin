-- Daily session log (src/application/session-log.lua, UTIL-08).
local rules = dofile("src/domain/session-log.lua")
local application = dofile("src/application/session-log.lua")

local on, day, files, ok = false, "2026-11-29", {}, true
local app = application.new({
  rules = rules,
  setting = function(key) assert(key == "session_log"); return on end,
  date = function(format) return format == "%Y-%m-%d" and day or "23:59:59" end,
  append = function(name, text) files[name] = (files[name] or "") .. text; return ok end,
})

assert(app.line("Hello") == false and next(files) == nil, "off by default: nothing written")
on = true
assert(app.line("Hello") == true and app.line("There") == true)
assert(files["lotj-log-2026-11-29.txt"] == "[23:59:59] Hello\n[23:59:59] There\n")
day = "2026-11-30"
assert(app.line("Next day") == true and files["lotj-log-2026-11-30.txt"] == "[23:59:59] Next day\n", "a new file each day")

local lines = app.status()
assert(lines[1] == "log ligado · hoje: lotj-log-2026-11-30.txt (1 linha)")
app.line("more")
assert(app.status()[1] == "log ligado · hoje: lotj-log-2026-11-30.txt (2 linhas)")
assert(app.status()[2] == "abra o arquivo no File Manager da aba (botão direito) · lotj-set session_log off desliga")

ok = false
local warned = app.line("lost")
assert(warned == false and app.warning() == "não salvo: o log do dia não pôde ser gravado", "a failed write is reported")
assert(app.warning() == nil, "once")
ok = true
on = false
assert(app.line("ignored") == false and app.status()[1] == "log desligado · lotj-set session_log on liga")
print("PASS: session lines go to the file of the day while session_log is on")
