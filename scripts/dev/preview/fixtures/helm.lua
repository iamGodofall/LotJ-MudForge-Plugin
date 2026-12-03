-- At the helm in space, a target locked, hyperdrive ready (deck.html#helm).
return {
  title = "Helm · in space, target locked",
  calls = {
    { "vitals", { hp = { text = "1600/1600", pct = 100 }, move = { text = "979/1000", pct = 98 } } },
    { "ship", { aboard = true, piloting = true, space = true },
      { gauges = { { id = "shield", label = "SH", text = "40/100", pct = 40 }, { id = "hull", label = "HL", text = "82/100", pct = 82 },
        { id = "energy", label = "EN", text = "61/100", pct = 61 } }, speed = "Sp: 120/250", piloting = true } },
    { "flight", { hyperReady = true } },
    { "target", { status = "sent", name = "Junker 24" } },
    -- The ship moved toward Junker 24: the cockpit's heading (SHIP-02).
    { "radar", { x = -50, y = -20, z = -20 }, {} },
    { "radar", { x = 0, y = 0, z = 0 }, {
      { name = "Junker 24", category = "ship", x = 300, y = 120, z = 120 },
      { name = "Kuat Station", category = "station", x = -500, y = -300, z = -40 },
      { name = "Junker 32", category = "ship", x = -900, y = 100, z = 60 } } },
  },
  lines = {
    { text = "Kessa says over the intercom, 'two contacts on our tail.'",
      chat = { channel = "local", sender = "Kessa", text = '"Two contacts on our tail."' } },
    { text = "The freighter shudders as the engines roar." },
    { text = "fire laser", kind = "echo" },
    { text = "\27[1;31mLaser fire streaks past the viewport.\27[0m" },
  },
}
