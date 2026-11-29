-- Text adapter (ONB-04, FND-02): game lines that carry a command become
-- MudForge hyperlinks. install(api, read) adds one trigger on every line;
-- read(line) -> true when it showed the line as a link (the trigger then
-- keeps the original line off the terminal). show(api) is the `show` port
-- of src/application/game-links.lua.

local function show(api)
  return function(line, commands)
    local options = { hint = commands[1], style = { underline = true } }
    if #commands > 1 then
      options.title, options.menu = "LOTJ", {}
      for _, command in ipairs(commands) do options.menu[#options.menu + 1] = { [command] = "send:" .. command } end
    end
    api.hyperlink(line, commands[1], options)
  end
end

local function install(api, read)
  if not (api.addTrigger and api.hyperlink) then return false end
  api.addTrigger("^", function(_, line)
    if read(line) then return false end
  end, { type = "regex", name = "lotj-game-links" })
  return true
end

return { show = show, install = install }
