-- Flight events (NAV-04..07): recognises the game lines that start or end a
-- flight state. Pure. Every line is copied from the upstream lotj-mudlet-ui
-- triggers, with the same match type (exact line or substring):
--   triggers/system-map (auto-radar, hyperspace-calculation),
--   triggers/layout (ship-launched, leave-ship), triggers/info-panel (chaff).

local EXACT = {
  ["The ship leaves the platform far behind as it completes its inaugural launch."] = "launch",
  ["Hyperjump complete."] = "hyperjump",
  ["[Status]: Hyperspace calculations have been completed."] = "hyperReady",
  -- Seen live 2026-12-02 (Z-95 loaner); LotJ sends no Ship.Info on landing.
  ["Landing sequence complete."] = "landed",
}

local CONTAINS = {
  { "The ship leaves the platform far behind as it flies into space", "launch" },
  { "A burst of chaff is released from the ship.", "chaff" },
  { "The chaff has cleared, leaving the ship vulnerable again.", "chaffClear" },
  { "You exit the ship.", "leftShip" },
}

-- classify(line): "launch", "hyperjump", "hyperReady", "chaff", "chaffClear",
-- "leftShip" or nil.
local function classify(line)
  if type(line) ~= "string" then return nil end
  local event = EXACT[line]
  for _, rule in ipairs(CONTAINS) do
    event = event or (line:find(rule[1], 1, true) and rule[2]) or nil
  end
  -- "You enter <ship> '<name>'." (live 2026-12-02): boarding sends no Ship.Info.
  if not event and line:match("^You enter .+ '[^']+'%.$") then event = "boarded" end
  return event
end

return { classify = classify }
