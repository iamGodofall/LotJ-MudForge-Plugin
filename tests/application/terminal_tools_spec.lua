-- Terminal tools (src/application/terminal-tools.lua, UTIL-07, UTIL-09) with recording ports.
local gradient = dofile("src/domain/gradient.lua")
local Tools = dofile("src/application/terminal-tools.lua")

local triggers, listeners, sent, online = {}, {}, {}, true
local tools = Tools.new({
  gradient = gradient,
  send = function(command) sent[#sent + 1] = command; return online end,
  addTrigger = function(pattern, callback, options)
    triggers[#triggers + 1] = { pattern = pattern, callback = callback, options = options, enabled = options.enabled }
    return #triggers
  end,
  enableTrigger = function(id) triggers[id].enabled = true end,
  disableTrigger = function(id) triggers[id].enabled = false end,
  setting = function() return false end,
  onChange = function(key, listener) listeners[key] = listener end,
})
local id = tools.install()
local gag = triggers[id]
assert(gag.pattern == [[^\s*$]] and gag.options.type == "regex" and gag.options.omitFromOutput == true)
assert(gag.enabled == false, "off by default")
gag.callback()
listeners.gag_blanklines(true)
assert(gag.enabled == true)
listeners.gag_blanklines(false)
assert(gag.enabled == false)
print("PASS: the blank-line gag follows gag_blanklines")

assert(#tools.gradient('"Hi" #ff0000 #0000ff', false) == 0 and sent[1] == "&#ff0000H&#0000ffi")
tools.gradient('"Hi" #ff0000 #0000ff', true)
assert(sent[2] == "colorcheck &#ff0000H&#0000ffi")
local lines = tools.gradient('"Hi" #ff0000', false)
assert(lines[1] == "gradiente inválido (colors)" and lines[2] == Tools.USAGE and #sent == 2)
online = false
assert(tools.gradient('"Hi" #ff0000 #0000ff', false)[1] == "sem conexão · nada enviado")
print("PASS: gradient and cgradient send the coded text")
