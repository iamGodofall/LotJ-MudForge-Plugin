-- Own terminal scrollback rules (src/domain/terminal-buffer.lua).
local rules = dofile("src/domain/terminal-buffer.lua")

do -- lines keep their order and the cap drops the oldest
  local buffer = rules.new(3)
  for id = 1, 5 do buffer.add({ id = id, text = "line " .. id }) end
  local list = buffer.list()
  assert(#list == 3 and list[1].id == 3 and list[3].text == "line 5", "capped to the newest 3")
  assert(buffer.size() == 3)
  list[1] = nil
  assert(buffer.list()[1].id == 3, "list() is a copy")
  print("PASS: the scrollback keeps its newest lines in order")
end

do -- remove(ids): only the ids it holds, in scrollback order
  local buffer = rules.new()
  for id = 1, 6 do buffer.add({ id = id, text = "x" }) end
  local removed = buffer.remove({ 5, 2, 99 })
  assert(#removed == 2 and removed[1] == 2 and removed[2] == 5, "held ids, oldest first")
  assert(buffer.size() == 4 and buffer.list()[2].id == 3)
  assert(#buffer.remove({}) == 0 and #buffer.remove(nil) == 0)
  print("PASS: retracted ids leave the scrollback")
end

do -- the default cap is 2000 lines
  local buffer = rules.new("not a number")
  for id = 1, rules.LIMIT + 5 do buffer.add({ id = id, text = "" }) end
  assert(buffer.size() == 2000 and rules.LIMIT == 2000 and buffer.list()[1].id == 6)
  print("PASS: 2000 lines by default")
end

do -- a password prompt makes the next command secret
  assert(rules.secretPrompt("Password:") and rules.secretPrompt("Enter your password: ")
    and rules.secretPrompt("New PASSWORD:"), "password prompts")
  assert(not rules.secretPrompt("Your password was changed.") and not rules.secretPrompt(nil)
    and not rules.secretPrompt("Name:"))
  print("PASS: password prompts are recognised")
end
