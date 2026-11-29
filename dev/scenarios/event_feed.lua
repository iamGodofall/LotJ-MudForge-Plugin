-- HUD-02: combat and flight lines become feed effects; the terminal toggle answers.
return { name = "event feed: numbers, flash, toasts and terminal", run = function(t)
  t.post("lotj-event-feed", "ready")
  t.line("Your blaster bolt hits a stormtrooper. (42)")
  local effect = t.last("lotj-event-feed", "effect")
  t.check(effect, "no effect message")
  t.eq(effect.effect.text, "42", "damage number")
  t.line("A stormtrooper's blaster bolt hits you.")
  t.eq(t.last("lotj-event-feed", "effect").effect.type, "flash", "hurt flash")
  t.line("A burst of chaff is released from the ship.")
  t.eq(t.last("lotj-event-feed", "toast").toast.text, "Chaff released", "flight toast")
  t.eq(#t.sends(), 0, "the feed is passive")
end }
