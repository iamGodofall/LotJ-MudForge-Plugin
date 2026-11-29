-- Daily session log (UTIL-08).
-- Ports: rules (src/domain/session-log.lua), setting(key) -> boolean,
-- date(format) -> text (os.date), append(name, text) -> boolean (appendPluginFile).
--   While session_log is on, each game line is appended, timestamped, to the
--   plugin file of the day (per world). warning() returns a failed write once.

local function new(ports)
  local written, today, failed, warned = 0, nil, false, false

  local function line(text)
    if ports.setting("session_log") ~= true then return false end
    local name = ports.rules.fileName(ports.date)
    if name ~= today then today, written = name, 0 end
    if ports.append(name, ports.rules.entry(ports.date, text)) ~= true then
      failed = true
      return false
    end
    written = written + 1
    return true
  end

  local function warning()
    if not failed or warned then return nil end
    warned = true
    return "não salvo: o log do dia não pôde ser gravado"
  end

  local function status()
    if ports.setting("session_log") ~= true then return { "log desligado · lotj-set session_log on liga" } end
    local name = ports.rules.fileName(ports.date)
    local count = name == today and written or 0
    return {
      ("log ligado · hoje: %s (%d %s)"):format(name, count, count == 1 and "linha" or "linhas"),
      "abra o arquivo no File Manager da aba (botão direito) · lotj-set session_log off desliga",
    }
  end

  return { line = line, warning = warning, status = status }
end

return { new = new }
