-- Autocargo rules (UTIL-05): LotJCommunity Autocargo 2.0. Pure.
-- The lines are the upstream triggers; the commands follow HELP CARGO
-- (buycargo|sellcargo <ship> <type> <amount>), quoted as upstream.

local PATTERNS = {
  { "^You purchased (.-) units of (.-) for (.-) credits%.$", "purchased" },
  { "^You sell (.-) units of (.-) for (.-) credits%.$", "sold" },
  { "^You don't have any free cargo space to store it in!$", "noSpace" },
  { "^Total profit, accounting for purchase price: (.-)%. Tax paid: (.-)%.$", "profit" },
}

local function number(text) return tonumber((tostring(text or ""):gsub(",", ""))) end

-- classify(line) -> event, data | nil. profit: { profit, tax } as numbers.
local function classify(line)
  if type(line) ~= "string" then return nil end
  for _, rule in ipairs(PATTERNS) do
    local a, b = line:match(rule[1])
    if a and rule[2] == "profit" then return "profit", { profit = number(a) or 0, tax = number(b) or 0 } end
    if a then return rule[2], {} end
  end
  return nil
end

local function trade(verb, ship, cargo, amount)
  return verb .. " '" .. ship .. "' '" .. cargo .. "' " .. amount
end

-- check(config, ship) -> nil | what is missing before a start (upstream autocargo.start),
-- and its locale key (I18N-02).
local function check(config, ship)
  if not ship then return "no ship: lotj-fly ship <name>", "fly.need.ship" end
  if not config.capacity then return "no capacity: lotj-cargo capacity <units>", "cargo.need.capacity" end
  if #config.planets < 2 then return "add at least two planets: lotj-cargo planet <name> (the start first)", "cargo.need.planets" end
  if #config.cargo ~= #config.planets then
    return "one cargo per planet, bought there and sold at the next: lotj-cargo cargo <type>", "cargo.need.cargo"
  end
  return nil
end

return {
  classify = classify, check = check,
  buy = function(ship, cargo, amount) return trade("buycargo", ship, cargo, amount) end,
  sell = function(ship, cargo, amount) return trade("sellcargo", ship, cargo, amount) end,
}
