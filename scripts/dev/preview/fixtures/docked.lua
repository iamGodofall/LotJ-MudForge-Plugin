-- At the helm, still docked: launch is there, land/chaff/hyperspace are not; hull low.
return {
  title = "Helm · docked, hull low",
  calls = {
    { "vitals", { hp = { text = "800/1600", pct = 50 }, move = { text = "979/1000", pct = 98 } } },
    { "ship", { aboard = true, piloting = true, space = false },
      { gauges = { { id = "shield", label = "SH", text = "0/100", pct = 0 }, { id = "hull", label = "HL", text = "18/100", pct = 18 },
        { id = "energy", label = "EN", text = "90/100", pct = 90 } }, speed = "Sp: 0/250", piloting = true } },
  },
  lines = { { text = "The ship's systems hum as you take the controls." } },
}
