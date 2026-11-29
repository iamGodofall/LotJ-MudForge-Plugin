-- Clickable game lines (ONB-04).
-- Ports: rules (src/domain/game-links.lua), setting(key) -> boolean,
-- show(line, commands): reprints the line as a link (first command on click,
-- every command in its right-click menu).
--   read(line) is called by a trigger on every line; true means the line was
--   reprinted as a link, so the trigger hides the original. While
--   clickable_links is off, or for a line with a `$` (MudForge colour codes in
--   the link text), the line is left as the game sent it.
--   After a mail or board header, each row links to `mail read N` or
--   `note read N` until a line that is not a row.

local function new(ports)
  local verb = nil

  local function read(line)
    if ports.setting("clickable_links") ~= true or type(line) ~= "string" then
      verb = nil
      return false
    end
    local command = verb and ports.rules.row(line, verb)
    local commands = { command }
    if not command then
      verb = ports.rules.header(line)
      commands = ports.rules.scan(line)
    end
    if #commands == 0 or line:find("$", 1, true) then return false end
    ports.show(line, commands)
    return true
  end

  return { read = read }
end

return { new = new }
