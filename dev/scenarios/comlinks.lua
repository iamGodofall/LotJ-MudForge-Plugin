-- COMMS-02: tuning a comlink stores it for the character and fills the Comlinks tab.
-- Uses a throwaway character name; it stays only in the DEV plugin's own storage.
return { name = "comlinks: channel and code per character on the Comms Hub", run = function(t)
  t.post("lotj-comms-hub", "ready")
  t.gmcp("Char.Info", { name = "LotjDevComlinks" })
  t.line("You tune a dev comlink to channel 4321.")
  t.line("You set a dev comlink to encryption code 12.")
  local shown = t.last("lotj-comms-hub", "comlinks")
  t.check(shown and shown.rows[1], "no comlinks message")
  t.eq(shown.rows[1].name, "a dev comlink", "name")
  t.eq(shown.rows[1].channel, 4321, "channel")
  t.eq(shown.rows[1].encryption, 12, "encryption")
  -- Char.Info is a login: only game-state's status probes may go out.
  local probes = { score = true, inventory = true, equipment = true, practice = true }
  local other = 0
  for _, sent in ipairs(t.sends()) do other = other + (probes[sent] and 0 or 1) end
  t.eq(other, 0, "storing comlinks is passive")
end }
