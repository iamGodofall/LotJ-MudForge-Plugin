-- lotj-console-frames.lua
-- Console mode for MudForge's own widgets (terminal, chat and any other the
-- client reports): setWidgetAppearance paints their frame as the LotJ console
-- (hull title strip, recessed bezel border, dark CRT body), so the whole
-- screen reads as one console. `off` clears exactly these fields back to the
-- theme defaults. Only ids in CONFIRMED or that
-- getWidgetSettings() returns are touched; others are added by the player.
-- ports: setWidgetAppearance, getWidgetSettings, own(id) -> true for our widgets

-- Ids the client has for its own widgets: "terminal" and "chat" (guide), and
-- "status", "map" and "group" (Party), confirmed in MudForge 2.0.6762.
local CONFIRMED = { "terminal", "chat", "status", "map", "group" }

local FRAME = {
  titleGradient = "linear-gradient(180deg,#8d8778,#6f6a5e)",
  titleTextColor = "#2a2822",
  backgroundColor = "#0b1108",
  borderColor = "#2b2a27",
  borderWidth = 4,
  borderRadius = 12,
  borderStyle = "solid",
  borderShadow = "0 0 0 2px #57534a, 0 8px 20px rgba(0,0,0,.6), inset 0 0 18px rgba(168,232,106,.08)",
}

local function new(ports)
  local function ids()
    local out, seen = {}, {}
    local function add(id)
      if type(id) == "string" and id ~= "" and not seen[id] and not (ports.own and ports.own(id)) then
        seen[id] = true
        out[#out + 1] = id
      end
    end
    for _, id in ipairs(CONFIRMED) do add(id) end
    local saved = ports.getWidgetSettings and ports.getWidgetSettings() or nil
    if type(saved) == "table" then
      local keys = {}
      for id in pairs(saved) do keys[#keys + 1] = id end
      table.sort(keys)
      for _, id in ipairs(keys) do add(id) end
    end
    return out
  end

  -- apply(list?) -> ids that took the frame.
  local function apply(list)
    local done = {}
    if not ports.setWidgetAppearance then return done end
    for _, id in ipairs(list or ids()) do
      local look = {}
      for key, value in pairs(FRAME) do look[key] = value end
      if ports.setWidgetAppearance(id, look) ~= false then done[#done + 1] = id end
    end
    return done
  end

  -- clear(list?): back to the theme's own frame for these fields.
  local function clear(list)
    local done = {}
    if not ports.setWidgetAppearance then return done end
    for _, id in ipairs(list or ids()) do
      local reset = {
        titleGradient = nil, titleTextColor = nil, backgroundColor = nil, borderColor = nil,
        borderWidth = nil, borderRadius = nil, borderStyle = nil, borderShadow = nil,
      }
      ports.setWidgetAppearance(id, reset)
      done[#done + 1] = id
    end
    return done
  end

  return { ids = ids, apply = apply, clear = clear, FRAME = FRAME }
end

return { new = new, CONFIRMED = CONFIRMED }
