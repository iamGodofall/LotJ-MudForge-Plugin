-- SHIP-02: in the pilot seat in space, two radar scans from two positions give
-- the heading, and the deck's canopy shows the contacts ahead. Run last (or
-- alone: `lotjdev canopy`) and the canopy stays up for a look without a ship;
-- `lotj-deck-theme <name>` then redraws it in each theme.
local function scan(t, at, lines)
  t.post("lotj-navigation", "radar")
  for _, line in ipairs(lines) do t.line(line) end
  t.line("Your Coordinates: " .. at)
  t.fireTimers(250)
end

return { name = "canopy: the pilot sees radar contacts through the canopy", run = function(t)
  t.gmcp("Ship.Info", { piloting = true, posX = -50, posY = -20, posZ = -20, speed = 120, maxSpeed = 250 })
  t.post("lotj-navigation", "ready")
  scan(t, "-50 -20 -20", {})
  t.gmcp("Ship.Info", { posX = 0, posY = 0, posZ = 0 })
  scan(t, "0 0 0", {
    "Light Freighter 'Junker 24' 300 120 120",
    "Kuat Station -500 -300 -40",
    "Light Freighter 'Junker 32' -900 100 60",
  })
  local view = t.last("lotj-deck", "view")
  t.check(view, "the deck published a view")
  local canopy = view.view.cockpit
  t.check(canopy, "the pilot seat shows the canopy")
  t.eq(canopy.space, true, "in space")
  t.eq(canopy.source, "move", "heading from the move")
  t.eq(#canopy.blips, 3, "every radar contact is placed")
  local ahead
  for _, blip in ipairs(canopy.blips) do
    if blip.name == "Junker 24" then ahead = blip end
  end
  t.check(ahead and ahead.inView, "the contact on the heading is in view")
  t.eq(#t.sends(), 2, "only the two radar clicks were sent")
end }
