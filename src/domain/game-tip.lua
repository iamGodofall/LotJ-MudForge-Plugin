-- COMMS-05: a LotJ tip line ("Tip: ...", "[TIP] ...", "(Tip) ...") and its
-- text, for the deck's tip popup. Pure. The formats are in PATTERNS (the
-- `tip on` format awaits a live capture: tests/fixtures/game-tips.tsv);
-- KNOWN holds the game's recurring hint lines seen live, which have no prefix.
local PATTERNS = {
  "^[Tt][Ii][Pp]%s*:%s*(.-)%s*$",
  "^%[%s*[Tt][Ii][Pp]%s*%]%s*:?%s*(.-)%s*$",
  "^%(%s*[Tt][Ii][Pp]%s*%)%s*:?%s*(.-)%s*$",
}

-- Live 2026-12-03: every few minutes, grey with RPC and OOC in cyan.
local KNOWN = {
  ["If you have any questions, you can ask on the RPC or OOC channels."] = true,
}

-- read(line) -> the tip's text, or nil when the line is no tip.
local function read(line)
  if type(line) ~= "string" then return nil end
  local clean = line:gsub("\27%[[%d;]*%a", ""):gsub("^%s+", ""):gsub("%s+$", "")
  if KNOWN[clean] then return clean end
  for _, pattern in ipairs(PATTERNS) do
    local text = clean:match(pattern)
    if text and text ~= "" then return text end
  end
  return nil
end

return { read = read, PATTERNS = PATTERNS, KNOWN = KNOWN }
