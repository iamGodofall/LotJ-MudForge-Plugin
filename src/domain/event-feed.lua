-- Event feed rules (HUD-02). Pure. Turns classified game events into screen
-- effects instead of more terminal text:
--   combat-line events -> a damage number, MISS, DODGE, or a hurt flash;
--   an HP drop between Char.Vitals packets -> a damage-taken number;
--   flight-events (upstream lotj-mudlet-ui lines) -> a toast.
-- A toast repeated within REPEAT_MS keeps its key and counts up (x2, x3...),
-- so a burst of the same event is one line on screen.
-- Text items carry `i18n`, their locale key (feed.*, I18N-02); the text is
-- the English default.

local REPEAT_MS = 4000

local COMBAT = {
  hit = function(event)
    local text = event.damage ~= nil and tostring(event.damage) or event.raw or "?"
    return { type = "number", tone = "dealt", text = text }
  end,
  miss = function() return { type = "number", tone = "miss", text = "MISS", i18n = "feed.miss" } end,
  dodge = function() return { type = "number", tone = "dodge", text = "DODGE", i18n = "feed.dodge" } end,
  hit_taken = function() return { type = "flash", tone = "hurt" } end,
}

local FLIGHT = {
  launch = "Launched",
  hyperjump = "Hyperjump complete",
  hyperReady = "Hyperspace calculations complete",
  chaff = "Chaff released",
  chaffClear = "Chaff cleared",
  leftShip = "You left the ship",
}

local function combat(event)
  local make = type(event) == "table" and COMBAT[event.kind]
  return make and make(event) or nil
end

local function hpDrop(last, hp)
  if type(last) ~= "number" or type(hp) ~= "number" or hp >= last then return nil end
  return { type = "number", tone = "taken", text = "-" .. (last - hp) }
end

local function flight(kind)
  local text = FLIGHT[kind]
  return text and { type = "toast", tone = "system", text = text, i18n = "feed." .. kind } or nil
end

-- toast(last, toast, now, nextKey): the toast to show; `last` is never changed.
local function toast(last, item, now, nextKey)
  if type(item) ~= "table" then return nil end
  if last and last.text == item.text and now - last.at < REPEAT_MS then
    return { key = last.key, text = item.text, tone = item.tone, count = last.count + 1, at = now }
  end
  return { key = nextKey, text = item.text, tone = item.tone, count = 1, at = now }
end

return { combat = combat, hpDrop = hpDrop, flight = flight, toast = toast, REPEAT_MS = REPEAT_MS }
