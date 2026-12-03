-- Player colours (UI-12): the action key colours and the text colours the
-- SETTINGS pad changes, laid over the deck theme's tokens. Pure.
-- new(themes) needs themes.contrast(a, b) and themes.mix(a, b, t)
-- (src/domain/deck-themes.lua).
-- merge(saved) -> { keys = { id = "#RRGGBB" }, text = { id = "#RRGGBB" } }: only
-- known ids with real colours.
-- vars(themeVars, saved) -> a copy of the theme tokens plus key-<id>-1/2/3/glow
-- for every key colour and the text overrides, each kept readable.
-- view(themeVars, saved) -> the rows the pad draws.

-- Key colours: the deck's .dk.<id> keys (src/adapters/ui/lotj-deck.lua). The
-- built-in shades are the deck CSS's own, so nothing changes until a pick.
local KEYS = {
  { id = "amber", shades = { "#FFDB80", "#FF9E1F", "#B25905", "#FF9E1F73" } },
  { id = "blue", shades = { "#A6E0FF", "#3399FF", "#0D4099", "#3399FF73" } },
  { id = "green", shades = { "#B2FFBF", "#33D966", "#0D732E", "#33D96673" } },
  { id = "red", shades = { "#FF9980", "#EB2E24", "#800D0A", "#EB2E2473" } },
}
-- Text colours: theme tokens. paper: game text; cream: highlights; note:
-- labels and hints; emote: emotes in the RP LOG.
local TEXT = { { id = "paper" }, { id = "cream" }, { id = "note" }, { id = "emote" } }

local LABEL = "#14120D" -- the dark key label (.dk color)
local WHITE, BLACK = "#FFFFFF", "#000000"

local function hex(value)
  if type(value) ~= "string" or not value:match("^#%x%x%x%x%x%x$") then return nil end
  return value:upper()
end

local function new(themes)
  local function merge(saved)
    saved = type(saved) == "table" and saved or {}
    local out = { keys = {}, text = {} }
    for group, list in pairs({ keys = KEYS, text = TEXT }) do
      local from = type(saved[group]) == "table" and saved[group] or {}
      for _, item in ipairs(list) do out[group][item.id] = hex(from[item.id]) end
    end
    return out
  end

  -- shades(base): top, middle, bottom, glow; the middle lightened until the
  -- dark label reads on it at 4.5:1.
  local function shades(base)
    local middle = base
    for _ = 1, 30 do
      if themes.contrast(LABEL, middle) >= 4.5 then break end
      middle = themes.mix(middle, WHITE, 0.12)
    end
    return { themes.mix(middle, WHITE, 0.5), middle, themes.mix(middle, BLACK, 0.55), middle .. "73" }
  end

  -- readable(colour, vars): moved toward white or black until it reads at
  -- 4.5:1 on both the theme's rows and wells.
  local function readable(colour, vars)
    local function worst(c) return math.min(themes.contrast(c, vars.row), themes.contrast(c, vars.well)) end
    local toward = themes.contrast(WHITE, vars.row) >= themes.contrast(BLACK, vars.row) and WHITE or BLACK
    for _ = 1, 40 do
      if worst(colour) >= 4.5 then break end
      colour = themes.mix(colour, toward, 0.12)
    end
    return colour
  end

  -- vars(themeVars, saved, opts): opts.soft (UI-13 reading aid) moves the
  -- theme's game text and highlights 15% toward its rows (less glare, same
  -- hue family), still readable; a colour the player picked is kept.
  local function vars(themeVars, saved, opts)
    local out = {}
    for key, value in pairs(themeVars) do out[key] = value end
    for _, item in ipairs(KEYS) do
      local list = saved.keys[item.id] and shades(saved.keys[item.id]) or item.shades
      out["key-" .. item.id .. "-1"], out["key-" .. item.id .. "-2"] = list[1], list[2]
      out["key-" .. item.id .. "-3"], out["key-" .. item.id .. "-glow"] = list[3], list[4]
    end
    for _, item in ipairs(TEXT) do
      -- A pick, or the theme's own colour: either way at least 4.5:1 on rows and wells.
      local colour = saved.text[item.id] or themeVars[item.id]
      if colour then out[item.id] = readable(colour, themeVars) end
    end
    if opts and opts.soft then
      for _, id in ipairs({ "paper", "cream" }) do
        if not saved.text[id] then out[id] = readable(themes.mix(themeVars[id], themeVars.row, 0.15), themeVars) end
      end
    end
    return out
  end

  local function view(themeVars, saved)
    local out, changed = { keys = {}, text = {} }, 0
    for _, item in ipairs(KEYS) do
      local pick = saved.keys[item.id]
      changed = changed + (pick and 1 or 0)
      out.keys[#out.keys + 1] = { id = item.id, value = pick or item.shades[2], default = item.shades[2], changed = pick ~= nil }
    end
    for _, item in ipairs(TEXT) do
      local pick = saved.text[item.id]
      changed = changed + (pick and 1 or 0)
      out.text[#out.text + 1] = { id = item.id, value = pick or themeVars[item.id], default = themeVars[item.id], changed = pick ~= nil }
    end
    out.changed = changed
    return out
  end

  return { merge = merge, vars = vars, view = view, KEYS = KEYS, TEXT = TEXT, LABEL = LABEL }
end

return { new = new }
