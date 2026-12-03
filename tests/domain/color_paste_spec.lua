-- Colour paste rules (src/domain/color-paste.lua, UTIL-07): upstream LotjColorPaste and color-copy.
local paste = dofile("src/domain/color-paste.lua")

assert(paste.strip("&RRed &Wwhite") == "Red white")
assert(paste.strip("&214orange&#ff8800hex&x") == "orangehex", "xterm and 24-bit codes go")
assert(paste.strip("a && b &- c") == "a & b ~ c", "&& is a literal &, &- a tilde")
assert(paste.strip("&q&Zx") == "x", "hidden garbage codes go")
assert(paste.strip("plain") == "plain")
print("PASS: strip removes the game's colour codes")

assert(paste.escape("&RRed & co") == "&&RRed && co")
print("PASS: escape doubles every &")

local from = paste.fromClient
assert(from("$RRed$n plain") == "&RRed plain", "letters map, resets drop")
assert(from("$kblack$yolive$mmauve$KGrey$MPink") == "&xblack&Oolive&pmauve&zGrey&PPink")
assert(from("$x3a$x214b$x015c") == "&Oa&214b&Wc", "xterm 0-15 as letters, 16-255 as &NNN")
assert(from("$XFF8800hot") == "&#ff8800hot")
assert(from("@Rbang@x9!@0") == "&Rbang&R!", "the @ dialect too")
assert(from("R&D $5 $x999 $z $") == "R&&D $5 $x999 $z $", "& doubled, unknown codes literal")
print("PASS: fromClient turns MudForge's copied colours into the game's codes")
