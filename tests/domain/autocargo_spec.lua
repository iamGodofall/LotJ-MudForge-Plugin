-- Autocargo rules (src/domain/autocargo.lua, UTIL-05): the Autocargo 2.0
-- lines and the HELP CARGO commands.
local rules = dofile("src/domain/autocargo.lua")

do
  assert(rules.classify("You purchased 100 units of Food for 2,000 credits.") == "purchased")
  assert(rules.classify("You sell 100 units of Food for 3,500 credits.") == "sold")
  assert(rules.classify("You don't have any free cargo space to store it in!") == "noSpace")
  local event, data = rules.classify("Total profit, accounting for purchase price: 1,500. Tax paid: 75.")
  assert(event == "profit" and data.profit == 1500 and data.tax == 75)
  event, data = rules.classify("Total profit, accounting for purchase price: lots. Tax paid: none.")
  assert(event == "profit" and data.profit == 0 and data.tax == 0)
  assert(rules.classify("Ana waves.") == nil and rules.classify(nil) == nil)
  print("PASS: the Autocargo 2.0 lines")
end

do
  assert(rules.buy("Red Five", "Food", 100) == "buycargo 'Red Five' 'Food' 100")
  assert(rules.sell("Red Five", "Food", 100) == "sellcargo 'Red Five' 'Food' 100")
  local route = { planets = { "A", "B" }, cargo = { "Food", "Ore" }, capacity = 100 }
  assert(rules.check(route, "Red Five") == nil)
  assert(rules.check(route, nil):find("lotj-fly ship", 1, true))
  assert(rules.check({ planets = { "A", "B" }, cargo = { "x", "y" } }, "S"):find("capacity", 1, true))
  assert(rules.check({ planets = { "A" }, cargo = { "x" }, capacity = 1 }, "S"):find("two planets", 1, true))
  assert(rules.check({ planets = { "A", "B" }, cargo = { "x" }, capacity = 1 }, "S"):find("one cargo per planet", 1, true))
  print("PASS: buy, sell and the start checks")
end
