-- Action requirements (src/domain/requirements.lua) over the generated data
-- (src/domain/action-requirements.lua from docs/ui/action-requirements.json).
local requirements = dofile("src/domain/requirements.lua")
local data = dofile("src/domain/action-requirements.lua")
local gates = dofile("src/domain/flight-gates.lua")
local rules = requirements.new(data)

do -- each condition: true, false, or unknown when its fact is absent
  local check = requirements.check
  local function is(requires, state, want, missing)
    local ok, why = check(requires, state)
    assert(ok == want, table.concat(requires, ",") .. " gave " .. tostring(ok))
    assert(table.concat(why, ",") == (missing or ""), "missing: " .. table.concat(why, ","))
  end
  is({}, {}, true)
  is({}, nil, true)
  is({ "aboard" }, {}, "unknown", "aboard")
  is({ "aboard" }, { aboard = true }, true)
  is({ "aboard", "piloting" }, { aboard = true, piloting = false }, false, "piloting")
  is({ "aboard", "piloting", "space" }, { aboard = true }, "unknown", "piloting,space")
  is({ "piloting", "space" }, { piloting = false }, false, "piloting")
  is({ "docked" }, { docked = true }, true)
  is({ "combat" }, { combat = true }, true)
  is({ "combat" }, { combat = false }, false, "combat")
  is({ "noCombat" }, { combat = false }, true)
  is({ "noCombat" }, { combat = true }, false, "noCombat")
  is({ "noCombat" }, {}, "unknown", "noCombat")
  is({ "position:resting" }, { position = "resting" }, true)
  is({ "position:standing" }, { position = "sleeping" }, false, "position:standing")
  is({ "position:standing" }, {}, "unknown", "position:standing")
  is({ "holds:comlink" }, { holds = { "A Wrist-mounted Comlink" } }, true)
  is({ "holds:comlink" }, { holds = { "a comlinker", "a datapad" } }, false, "holds:comlink")
  is({ "holds:comlink" }, { holds = {} }, false, "holds:comlink")
  is({ "holds:comlink" }, {}, "unknown", "holds:comlink")
  is({ "wields" }, { wields = false }, false, "wields")
  is({ "roomFlag:safe" }, { roomFlags = { safe = true } }, true)
  is({ "roomFlag:safe" }, { roomFlags = {} }, false, "roomFlag:safe")
  is({ "exit" }, { exits = 2 }, true)
  is({ "exit" }, { exits = 0 }, false, "exit")
  is({ "target" }, { target = "Raider" }, true)
  is({ "target" }, { target = "" }, false, "target")
  is({ "target" }, { target = false }, false, "target")
  is({ "flying" }, { flying = true }, "unknown", "flying")
  print("PASS: conditions are true, false or unknown")
end

do -- allowed(actionId, state)
  assert(rules.allowed("launch", { aboard = true, piloting = true }) == true)
  local ok, missing = rules.allowed("land", { aboard = true, piloting = true, space = false })
  assert(ok == false and missing[1] == "space")
  ok, missing = rules.allowed("fire", { aboard = true, space = true })
  assert(ok == "unknown" and missing[1] == "target", "no target fact yet")
  assert(rules.allowed("rest", {}) == true, "no requirements: always usable")
  -- skill:<name> reads the learned skills from `practice` (DECK-5).
  ok, missing = rules.allowed("search", {})
  assert(ok == "unknown" and missing[1] == "skill:search", "skills not read yet: shown")
  assert(rules.allowed("search", { skills = { research = true } }) == false, "not learned: hidden")
  assert(rules.allowed("search", { skills = { search = true } }) == true)
  ok, missing = rules.allowed("nope", { aboard = true })
  assert(ok == "unknown" and #missing == 0, "an action without an entry is never hidden")
  assert(rules.command("course") == "course" and rules.command("nope") == nil)
  print("PASS: allowed() reads the action's requirements")
end

do -- the facts the data needs, for the probes of src/application/game-state.lua
  assert(requirements.fact("position:resting") == "position" and requirements.fact("noCombat") == "combat")
  assert(requirements.fact("holds:x") == "holds" and requirements.fact("roomFlag:x") == "roomFlags")
  assert(requirements.fact("exit") == "exits" and requirements.fact("aboard") == "aboard")
  assert(requirements.fact("flying") == nil)
  local needed = rules.needed()
  assert(needed.aboard and needed.piloting and needed.space and needed.exits and needed.target)
  assert(needed.position == nil, "no deck action needs the position yet")
  local custom = requirements.new({ actions = { x = { command = "x", requires = { "position:standing", "wields" } } } })
  assert(custom.needed().position and custom.needed().wields)
  print("PASS: needed() lists the facts the actions read")
end

do -- the data agrees with flight-gates (NAV-10) on every flight key and ship state
  local KEYS = {
    pilot = { LAUNCH = "launch", LAND = "land", COURSE = "course", SPEED = "speed", FACE = "face",
      MATCHVECTOR = "matchvector", AUTOPILOT = "autopilot" },
    nav = { CALCULATE = "calculate", RADAR = "radar", PROXIMITY = "proximity" },
  }
  local states = { gates.ship({}) }
  for _, piloting in ipairs({ false, true }) do
    states[#states + 1] = gates.ship({ hull = 1, piloting = piloting })
    states[#states + 1] = gates.ship({ hull = 1, piloting = piloting, posX = 0 })
  end
  local checked = 0
  for station, labels in pairs(KEYS) do
    for label, id in pairs(labels) do
      for _, state in ipairs(states) do
        local blocked = #gates.gates(station, { { label = label } }, state) > 0
        local ok = rules.allowed(id, state)
        assert(blocked == (ok == false), label .. " disagrees with flight-gates")
        checked = checked + 1
      end
      local blocked = #gates.gates(station, { { label = label } }, nil) > 0
      assert(not blocked and rules.allowed(id, {}) ~= false, label .. ": an unknown state hides nothing")
    end
  end
  assert(checked == 50)
  print("PASS: requirements agree with flight-gates")
end
