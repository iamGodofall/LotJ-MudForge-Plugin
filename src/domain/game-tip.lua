-- COMMS-05: a LotJ tip line ("Tip: ...", "[TIP] ...", "(Tip) ...") and its
-- text, for the deck's tip popup. Pure. The formats are in PATTERNS (the
-- in-game format awaits a live capture: tests/fixtures/game-tips.tsv).
local PATTERNS = {
  "^[Tt][Ii][Pp]%s*:%s*(.-)%s*$",
  "^%[%s*[Tt][Ii][Pp]%s*%]%s*:?%s*(.-)%s*$",
  "^%(%s*[Tt][Ii][Pp]%s*%)%s*:?%s*(.-)%s*$",
}

-- read(line) -> the tip's text, or nil when the line is no tip.
local function read(line)
  if type(line) ~= "string" then return nil end
  local clean = line:gsub("\27%[[%d;]*%a", ""):gsub("^%s+", "")
  for _, pattern in ipairs(PATTERNS) do
    local text = clean:match(pattern)
    if text and text ~= "" then return text end
  end
  return nil
end

return { read = read, PATTERNS = PATTERNS }
