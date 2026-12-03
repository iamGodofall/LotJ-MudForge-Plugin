-- Terminal tools (UTIL-07, UTIL-09).
-- Ports: gradient (src/domain/gradient.lua), send(command) -> boolean,
-- addTrigger(pattern, callback, options) -> id, enableTrigger(id), disableTrigger(id),
-- setting(key) -> boolean, onChange(key, listener).
--   UTIL-09: gags blank lines (upstream triggers/extras/gag_blanklines: ^\s*$)
--            with omitFromOutput while gag_blanklines is on.
--   UTIL-07: `gradient "text" [n] [rgb|hsv|lab] <colours>` sends the coded
--            text; `cgradient ...` sends it to `colorcheck` to preview it first.
--            `lotj-paste plain|escape|colors <text>` puts the text in the
--            command line (prefill) without codes, with the codes escaped, or
--            with MudForge's copied colours turned into the game's codes.
--            Optional ports: paste (src/domain/color-paste.lua), prefill(text).

local USAGE = 'usage: gradient "text" [n] [rgb|hsv|lab] #rrggbb #rrggbb ... (or codes 000-255)'

local PASTE_USAGE = "usage: lotj-paste plain|escape|colors <text> (the result goes in the command line)"

local function new(ports)
  -- say(key, default, vars): the text in the player's language (t, I18N-02), else the English here.
  local function say(key, default, vars)
    if ports.t then return ports.t(key, vars, default) end
    return (default:gsub("%%{([%w_]+)}", function(name) return tostring(vars[name]) end))
  end
  local function install()
    local id = ports.addTrigger([[^\s*$]], function() end,
      { type = "regex", omitFromOutput = true, enabled = ports.setting("gag_blanklines") == true })
    ports.onChange("gag_blanklines", function(on)
      if on then ports.enableTrigger(id) else ports.disableTrigger(id) end
    end)
    return id
  end

  -- gradient(args, preview): lines to print; sends one command when the arguments parse.
  local function gradient(args, preview)
    local options, reason = ports.gradient.parse(args)
    if not options then
      return { say("tools.gradient.invalid", "invalid gradient (%{reason})", { reason = reason }), say("tools.gradient.usage", USAGE) }
    end
    local coded = ports.gradient.render(options.text, options.granularity, options.mode, options.colors)
    local command = (preview and "colorcheck " or "") .. coded
    if not ports.send(command) then return { say("tools.offline", "not connected · nothing sent") } end
    return {}
  end

  local PASTE = { plain = "strip", escape = "escape", colors = "fromClient", colours = "fromClient" }

  -- paste(args): lines to print; prefills the command line when the arguments parse.
  local function paste(args)
    local mode, text = (type(args) == "string" and args or ""):match("^%s*(%S+)%s(.-)%s*$")
    if not PASTE[mode] or text == "" then return { say("tools.paste.usage", PASTE_USAGE) } end
    ports.prefill(ports.paste[PASTE[mode]](text))
    return {}
  end

  return { install = install, gradient = gradient, paste = paste }
end

return { new = new, USAGE = USAGE, PASTE_USAGE = PASTE_USAGE }
