-- Terminal tools (UTIL-07, UTIL-09).
-- Ports: gradient (src/domain/gradient.lua), send(command) -> boolean,
-- addTrigger(pattern, callback, options) -> id, enableTrigger(id), disableTrigger(id),
-- setting(key) -> boolean, onChange(key, listener).
--   UTIL-09: gags blank lines (upstream triggers/extras/gag_blanklines: ^\s*$)
--            with omitFromOutput while gag_blanklines is on.
--   UTIL-07: `gradient "text" [n] [rgb|hsv|lab] <colours>` sends the coded
--            text; `cgradient ...` sends it to `colorcheck` to preview it first.

local USAGE = 'uso: gradient "texto" [n] [rgb|hsv|lab] #rrggbb #rrggbb ... (ou códigos 000-255)'

local function new(ports)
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
    if not options then return { "gradiente inválido (" .. reason .. ")", USAGE } end
    local coded = ports.gradient.render(options.text, options.granularity, options.mode, options.colors)
    local command = (preview and "colorcheck " or "") .. coded
    if not ports.send(command) then return { "sem conexão · nada enviado" } end
    return {}
  end

  return { install = install, gradient = gradient }
end

return { new = new, USAGE = USAGE }
