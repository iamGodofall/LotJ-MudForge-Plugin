-- HUD-04: Char.Enemy reaches the opponent panel; a button sends one sourced command.
return { name = "opponent panel: name, bar and quick actions", run = function(t)
  t.post("lotj-opponent", "ready")
  t.gmcp("Char.Enemy", { name = "&Ra &Wstormtrooper", percent = 42 })
  local message = t.last("lotj-opponent", "opponent")
  t.check(message, "no opponent message")
  t.eq(message.view.name, "a stormtrooper", "colour codes stripped")
  t.eq(message.view.band, "mid", "bar band")
  t.gmcp("Char.Enemy", {})
  t.eq(t.last("lotj-opponent", "opponent").view.visible, false, "the fight ends")
  t.eq(#t.sends(), 0, "the panel sends nothing by itself")
end }
