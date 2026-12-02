-- Deck themes: neutral and one console per clan. Pure.
-- The clan colours come from the game's own `clans` list (live 2026-12-02),
-- where each clan name is drawn as a colour gradient:
--   The Galactic Republic            #A11477 -> #FF6F4B (magenta -> coral)
--   Confederacy of Independent Systems #3A3276 -> #8E7F32 (indigo -> olive gold)
--   Lorellian Raiders                dark red -> grey (256-colour 88..240)
--   Durafly                          #8A8D91 -> #FFFFFF (steel -> white)
--   The Jedi Order                   #512714 -> #884222 (brown -> copper)
--   Merr-Sonn Munitions              #3F6B4F -> #CBA44B (green -> gold)
-- "A Neutral Government" is plain white: the neutral theme.
-- Each theme sets the deck's CSS tokens: the hull (case, bar, panel, row,
-- well), its strokes, the text warm tones (paper, cream, note, emote) and
-- the accent that takes amber's place.

local NEUTRAL = {
  case = "#26231F", bar = "#1A1815", panel = "#2F2C27", stroke = "#5C574E", ["stroke-lo"] = "#4A463F",
  edge = "#6B665C", well = "#14120F", row = "#2A2723", note = "#8A7A50", paper = "#E8D9B5",
  cream = "#FFE7B0", amber = "#F0B13A", emote = "#CFA45A",
}

local function shade(base, overrides)
  local out = {}
  for key, value in pairs(base) do out[key] = value end
  for key, value in pairs(overrides) do out[key] = value end
  return out
end

local THEMES = {
  neutral = { label = "NEUTRAL", vars = NEUTRAL },
  republic = { label = "REPUBLIC", clan = "The Galactic Republic", vars = shade(NEUTRAL, {
    case = "#1E1418", bar = "#160E12", panel = "#2A1B22", stroke = "#6A3A52", ["stroke-lo"] = "#55304A",
    edge = "#7A4A62", well = "#100A0D", row = "#24161D", note = "#A06070", paper = "#F4D6DC",
    cream = "#FFD2C4", amber = "#FF6F4B", emote = "#E58A9A" }) },
  cis = { label = "CIS", clan = "Confederacy of Independent Systems", vars = shade(NEUTRAL, {
    case = "#17162A", bar = "#10101F", panel = "#232140", stroke = "#4F4A7A", ["stroke-lo"] = "#403C66",
    edge = "#605A8C", well = "#0C0B18", row = "#1D1B36", note = "#8E7F32", paper = "#E6E0C2",
    cream = "#F2E6A8", amber = "#C9B15A", emote = "#B8A75A" }) },
  raiders = { label = "RAIDERS", clan = "Lorellian Raiders", vars = shade(NEUTRAL, {
    case = "#1C1414", bar = "#140E0E", panel = "#2A1F1F", stroke = "#5E4848", ["stroke-lo"] = "#4C3A3A",
    edge = "#6E5858", well = "#0F0A0A", row = "#241A1A", note = "#8A6060", paper = "#E8D2D0",
    cream = "#F2C8C0", amber = "#D04A3A", emote = "#C88080" }) },
  durafly = { label = "DURAFLY", clan = "Durafly", vars = shade(NEUTRAL, {
    case = "#1B1D20", bar = "#131517", panel = "#26292D", stroke = "#55595F", ["stroke-lo"] = "#45484D",
    edge = "#6A6F75", well = "#0D0E10", row = "#202326", note = "#8A8D91", paper = "#EEF0F2",
    cream = "#FFFFFF", amber = "#E8EAEC", emote = "#B1B3B6" }) },
  jedi = { label = "JEDI ORDER", clan = "The Jedi Order", vars = shade(NEUTRAL, {
    case = "#1D1610", bar = "#15100B", panel = "#2B2118", stroke = "#5E4630", ["stroke-lo"] = "#4C3926",
    edge = "#70553B", well = "#100C08", row = "#251C14", note = "#884222", paper = "#EAD9C2",
    cream = "#F5DDB8", amber = "#C8763E", emote = "#B9794A" }) },
  merrsonn = { label = "MERR-SONN", clan = "Merr-Sonn Munitions", vars = shade(NEUTRAL, {
    case = "#141B16", bar = "#0E140F", panel = "#1E2A22", stroke = "#3F6B4F", ["stroke-lo"] = "#335640",
    edge = "#50805F", well = "#0A0F0B", row = "#19231C", note = "#6E8A5A", paper = "#E2E6C8",
    cream = "#EEE2A8", amber = "#CBA44B", emote = "#A9B56A" }) },
}

local ORDER = { "neutral", "republic", "cis", "raiders", "durafly", "jedi", "merrsonn" }

-- get(name): the theme (neutral when unknown).
local function get(name)
  return THEMES[name] or THEMES.neutral
end

-- id(name): the theme id for a name, id or label ("Jedi", "jedi order"), or nil.
local function id(name)
  if type(name) ~= "string" then return nil end
  local wanted = name:lower():gsub("^%s+", ""):gsub("%s+$", "")
  for _, key in ipairs(ORDER) do
    local theme = THEMES[key]
    if key == wanted or theme.label:lower() == wanted or (theme.clan and theme.clan:lower() == wanted) then return key end
  end
  return nil
end

-- list(): { { id, label } } in menu order.
local function list()
  local out = {}
  for _, key in ipairs(ORDER) do out[#out + 1] = { id = key, label = THEMES[key].label } end
  return out
end

return { get = get, id = id, list = list, ORDER = ORDER }
