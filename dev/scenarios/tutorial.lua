-- ONB-01: the tutorial window answers with its current step. Read-only: it
-- moves no step, because progress is saved in the real world table.
return { name = "tutorial: the window shows the saved step", run = function(t)
  t.post("lotj-tutorial", "ready")
  local step = t.last("lotj-tutorial", "step").step
  t.eq(step.total, 8, "eight steps")
  t.eq(type(step.title), "string", "the step has a title")
end }
