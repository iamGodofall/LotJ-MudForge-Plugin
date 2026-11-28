-- UTIL-07 acceptance: gradient/cgradient commands (not automation: one send per
-- typed command). Colour copy needs a mouse-selection and clipboard API that
-- the MudForge guide does not offer, so it stays a documented gap.
local fake_host = dofile("tests/support/fake_host.lua")

local host = fake_host.new()
host.loadPlugin()
host.commands["gradient"]('"Hi" #ff0000 #0000ff')
host.commands["cgradient"]('"Hi" 1 hsv 196 021')
assert(#host.sends == 2 and host.sends[1] == "&#ff0000H&#0000ffi" and host.sends[2]:find("^colorcheck &#ff0000H"))
host.commands["gradient"]("oops")
assert(#host.sends == 2, "bad arguments send nothing")
print("PASS: UTIL-07 gradient and cgradient")
