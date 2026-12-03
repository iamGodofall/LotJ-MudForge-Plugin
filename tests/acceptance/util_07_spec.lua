-- UTIL-07 acceptance: gradient/cgradient commands (not automation: one send per
-- typed command) and lotj-paste. MudForge copies coloured text itself (Settings →
-- Copying Colours, $ or @ dialect) but has no clipboard API, so lotj-paste takes
-- the pasted text as its argument and puts the result back in the command line.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
host.commands["gradient"]('"Hi" #ff0000 #0000ff')
host.commands["cgradient"]('"Hi" 1 hsv 196 021')
assert(#host.sends == 2 and host.sends[1] == "&#ff0000H&#0000ffi" and host.sends[2]:find("^colorcheck &#ff0000H"))
host.commands["gradient"]("oops")
assert(#host.sends == 2, "bad arguments send nothing")
print("PASS: UTIL-07 gradient and cgradient")

local function prefills()
  local out = {}
  -- The deck is on: the result goes to its CMD line (MudForge's prompt is hidden under it).
  for _, m in ipairs(host.messages["lotj-deck"] or {}) do if m.event == "prefill" then out[#out + 1] = m.text end end
  return out
end
host.commands["lotj-paste"]("colors $RRed$n & $Xff8800hex")
host.commands["lotj-paste"]("plain &RRed")
host.commands["lotj-paste"]("nope")
local filled = prefills()
assert(#filled == 2 and filled[1] == "&RRed && &#ff8800hex" and filled[2] == "Red", table.concat(filled, "|"))
assert(#host.sends == 2, "lotj-paste never sends")
print("PASS: UTIL-07 lotj-paste")
