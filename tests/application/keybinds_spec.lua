-- Key binding use case (src/application/keybinds.lua) with recording ports.
local bindings = dofile("src/domain/keybinds.lua")
local Keys = dofile("src/application/keybinds.lua")

local macros, listeners, tabs = {}, {}, {}
local switches = { numpad_movement = true, numpad_scanning = false, chat_tab_keys = false }
local ids = Keys.new({
  bindings = bindings,
  addMacro = function(key, action, options)
    if key == "Ctrl+Numpad 5" then return nil end -- the client may refuse a key
    macros[#macros + 1] = { key = key, action = action, options = options, enabled = options.enabled }
    return #macros
  end,
  enableMacro = function(id) macros[id].enabled = true end,
  disableMacro = function(id) macros[id].enabled = false end,
  setting = function(key) return switches[key] end,
  onChange = function(key, listener) listeners[key] = listener end,
  selectTab = function(index) tabs[#tabs + 1] = index end,
}).install()

assert(#macros == #bindings.list - 1 and #ids.numpad_scanning == 10)
local function find(key)
  for _, macro in ipairs(macros) do
    if macro.key == key then return macro end
  end
end
assert(find("Numpad 8").enabled == true and find("Numpad 8").action == "north" and find("Numpad 8").options.name == "LOTJ Numpad 8")
assert(find("Ctrl+Numpad 8").enabled == false and find("Alt+3").enabled == false)
find("Alt+3").action("Alt+3")
assert(tabs[1] == 3 and find("Alt+3").options.description == "Comms Hub tab 3")
listeners.chat_tab_keys(true)
assert(find("Alt+0").enabled == true)
listeners.numpad_movement(false)
assert(find("Numpad 8").enabled == false and find("NumpadAdd").enabled == false)
print("PASS: macros follow their settings; Alt keys select a hub tab")
