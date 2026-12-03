-- Colour paste (UTIL-07): a port of LotJCommunity LotjColorPaste
-- (strip_colours by Xavious, escape_colours) and of the colour table in
-- lotj-mudlet-ui src/scripts/color-copy. Pure.
--   strip(s):   text with the game's & colour codes removed ("&-" is "~").
--   escape(s):  every "&" doubled so the game shows the codes as typed.
--   fromClient(s): text MudForge copied with its colours ($ or @ dialect:
--   $r, $x214, $Xff8800, $n) turned into the game's codes: the 16 letters
--   and $x0-15 to &x &r &g &O &b &p &c &w &z &R &G &Y &B &P &C &W, $x16-255
--   to &NNN, $Xrrggbb to &#rrggbb; resets are dropped; a literal & is doubled.

local function strip(s)
  s = s:gsub("&%-", "~")
  s = s:gsub("&&", "\0")
  s = s:gsub("&#%x%x%x%x%x%x", "")
  s = s:gsub("&%d%d%d", "")
  s = s:gsub("&[^xcmyrgbwCMYRGBWD]", "")
  s = s:gsub("&%a([^&]*)", "%1")
  return (s:gsub("%z", "&"))
end

local function escape(s) return (s:gsub("&", "&&")) end

-- ANSI 0..15 in the game's letters (upstream color-copy baseAnsiMap).
local GAME = { "&x", "&r", "&g", "&O", "&b", "&p", "&c", "&w", "&z", "&R", "&G", "&Y", "&B", "&P", "&C", "&W" }
-- MudForge's letters ($k = 30 ... $W = 97) as ANSI 0..15.
local LETTER = {}
for i, letter in ipairs({ "k", "r", "g", "y", "b", "m", "c", "w", "K", "R", "G", "Y", "B", "M", "C", "W" }) do
  LETTER[letter] = GAME[i]
end

local function xterm(digits)
  local n = tonumber(digits)
  if n > 255 then return nil end
  return n < 16 and GAME[n + 1] or ("&%03d"):format(n)
end

-- One code after the sigil at text[i]: game code (or "") and the next index, or nil.
local function code(text, i)
  local hex = text:match("^X(%x%x%x%x%x%x)", i + 1)
  if hex then return "&#" .. hex:lower(), i + 8 end
  local digits = text:match("^x(%d%d?%d?)", i + 1)
  if digits then
    local out = xterm(digits)
    if out then return out, i + 2 + #digits end
    return nil
  end
  local c = text:sub(i + 1, i + 1)
  if c == "n" or c == "0" then return "", i + 2 end
  if LETTER[c] then return LETTER[c], i + 2 end
  return nil
end

local function fromClient(text)
  local out, i = {}, 1
  while i <= #text do
    local c = text:sub(i, i)
    local game, nextIndex
    if c == "$" or c == "@" then game, nextIndex = code(text, i) end
    if game then
      out[#out + 1] = game
      i = nextIndex
    else
      out[#out + 1] = c == "&" and "&&" or c
      i = i + 1
    end
  end
  return table.concat(out)
end

return { strip = strip, escape = escape, fromClient = fromClient }
