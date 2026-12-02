-- NAV-02/03: proximity is one explicit command; a cockpit refusal or control failure ends a scan.
return { name = "radar: proximity click and cockpit refusal", run = function(t)
  t.post("lotj-navigation", "ready")
  t.post("lotj-navigation", "proximity")
  t.eq(t.lastSend(), "proximity", "proximity command")
  t.post("lotj-navigation", "radar")
  t.line("You must be in the cockpit or turret of a ship to do that!")
  t.eq(t.last("lotj-navigation", "position").scanState, "rejected", "refusal ends the scan")
  t.eq(#t.sends(), 2, "two clicks, two sends")
  -- NAV-03: the control failure seen live after Radar or Proximity.
  t.post("lotj-navigation", "radar")
  t.line("You fail to work the controls properly.")
  t.eq(t.last("lotj-navigation", "position").scanState, "failed", "control failure ends the scan")
end }
