-- Pure domain spec for the tutorial (src/domain/tutorial.lua, ONB-01).
local tutorial = dofile("src/domain/tutorial.lua")
local TOTAL = #tutorial.STEPS

do -- saved progress is cleaned
  local fresh = tutorial.normalize(nil)
  assert(fresh.step == 1 and fresh.status == "new" and next(fresh.tried) == nil)
  local odd = tutorial.normalize({ step = 99, status = "weird", tried = { ["look:1"] = true, [3] = true, x = "yes" } })
  assert(odd.step == TOTAL and odd.status == "new" and odd.tried["look:1"] and odd.tried[3] == nil and odd.tried.x == nil)
  assert(tutorial.normalize({ step = -4 }).step == 1 and tutorial.normalize({ step = "2.7" }).step == 2)
  assert(tutorial.normalize({ status = "done", tried = 5 }).status == "done")
  print("PASS: saved progress is cleaned")
end

do -- transitions return new tables
  local start = tutorial.normalize({})
  local second = tutorial.move(start, 1)
  assert(second.step == 2 and second.status == "active" and start.step == 1, "move does not change the old table")
  assert(tutorial.move(start, -1).step == 1 and tutorial.go(start, TOTAL + 5).step == TOTAL, "clamped")
  local skipped = tutorial.skip(second)
  assert(skipped.status == "skipped" and skipped.step == 2)
  local done = tutorial.finish(second)
  assert(done.status == "done" and done.step == TOTAL)
  local marked = tutorial.mark(second, 1)
  assert(marked.tried["look:1"] and not second.tried["look:1"])
  assert(tutorial.mark(second, 9) == second, "no such action")
  local again = tutorial.restart(marked)
  assert(again.step == 1 and again.status == "active" and again.tried["look:1"], "restart keeps the ticks")
  print("PASS: move, skip, finish, mark and restart")
end

do -- view and auto open
  local view = tutorial.view(tutorial.mark(tutorial.go(tutorial.normalize({}), 2), 2))
  assert(view.index == 2 and view.total == TOTAL and view.id == "look" and not view.first and not view.last)
  assert(view.actions[1].tried == false and view.actions[2].tried == true and view.actions[2].kind == "send")
  assert(tutorial.view(tutorial.normalize({})).first and tutorial.view(tutorial.go(tutorial.normalize({}), TOTAL)).last)
  assert(tutorial.autoOpen(tutorial.normalize({})) and tutorial.autoOpen(tutorial.go(tutorial.normalize({}), 3)))
  assert(not tutorial.autoOpen(tutorial.normalize({ status = "skipped" })))
  assert(not tutorial.autoOpen(tutorial.normalize({ status = "done" })))
  print("PASS: view and auto open")
end

do -- step data
  local ids = {}
  for _, step in ipairs(tutorial.STEPS) do
    assert(not ids[step.id] and step.title ~= "" and step.body ~= "", "step " .. step.id)
    ids[step.id] = true
    for _, action in ipairs(step.actions) do
      assert(action.label and (action.command or action.topic or action.target), step.id .. " action")
    end
  end
  assert(tutorial.STEPS[1].id == "welcome" and tutorial.STEPS[TOTAL].id == "farewell", "welcome first, farewell last")
  print("PASS: step data")
end
