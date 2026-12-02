-- Deck themes: neutral and one console per clan. Pure.
-- A theme is a whole console, not a recolour (docs/ui/README.md "Console per
-- theme"): each has its own hardware (`hw`: the deck's data-hw, which
-- reshapes keys, panels, hull and titles), its colours, its holo map
-- screen and the tokens of its pads (the UI kit windows).
-- The clan colours come from the game's own `clans` list (live 2026-12-02),
-- where each clan name is drawn as a colour gradient:
--   The Galactic Republic            #A11477 -> #FF6F4B (magenta -> coral)
--   Confederacy of Independent Systems #3A3276 -> #8E7F32 (indigo -> olive gold)
--   Lorellian Raiders                dark red -> grey (256-colour 88..240)
--   Durafly                          #8A8D91 -> #FFFFFF (steel -> white)
--   The Jedi Order                   #512714 -> #884222 (brown -> copper)
--   Merr-Sonn Munitions              #3F6B4F -> #CBA44B (green -> gold)
-- "A Neutral Government" is plain white: the neutral theme. The Empire
-- console is the one approved in Figma (gunmetal bridge, red vector screens).

local NEUTRAL = {
  case = "#26231F", bar = "#1A1815", panel = "#2F2C27", stroke = "#5C574E", ["stroke-lo"] = "#4A463F",
  edge = "#6B665C", well = "#14120F", row = "#2A2723", note = "#8A7A50", paper = "#E8D9B5",
  cream = "#FFE7B0", amber = "#F0B13A", emote = "#CFA45A",
  -- hardware tokens
  ["key-radius"] = "3px", ["box-radius"] = "2px",
  hull = "repeating-linear-gradient(90deg,#FFFFFF08 0 1px,transparent 1px 6px),#26231F",
  title = "\"Bruno Ace SC\",\"Share Tech Mono\",sans-serif", ["title-track"] = "0px",
  -- holo map screen
  ["holo-bg1"] = "#0D2238", ["holo-bg2"] = "#03070C", ["holo-edge"] = "#3B6F92", ["holo-ink"] = "#E6F6FF",
  ["holo-dim"] = "#6FA8C8", ["holo-line"] = "#4FB8E8", ["holo-trail"] = "#D4F6FF", ["holo-glass"] = "#061624E6",
  ["holo-hi"] = "#6FD8FF", ["map-top"] = "#0E4560", ["map-edge"] = "#6FD8FF", ["map-edge-lo"] = "#2E7FA6",
  ["map-left"] = "#06273A", ["map-right"] = "#0A3550", ["map-hover"] = "#2B87B0", ["map-here"] = "#FFB22E",
  ["map-far-top"] = "#0A2536", ["map-far-side"] = "#051522", ["map-far-edge"] = "#2A5F7C",
}

local function shade(base, overrides)
  local out = {}
  for key, value in pairs(base) do out[key] = value end
  for key, value in pairs(overrides) do out[key] = value end
  return out
end

-- screen(colour set): the holo map tokens for a screen colour.
local function screen(bg1, bg2, edge, ink, dim, line, hi, top, left, right, far)
  return { ["holo-bg1"] = bg1, ["holo-bg2"] = bg2, ["holo-edge"] = edge, ["holo-ink"] = ink, ["holo-dim"] = dim,
    ["holo-line"] = line, ["holo-trail"] = ink, ["holo-glass"] = bg2 .. "E6", ["holo-hi"] = hi,
    ["map-top"] = top, ["map-edge"] = hi, ["map-edge-lo"] = edge, ["map-left"] = left, ["map-right"] = right,
    ["map-hover"] = line, ["map-far-top"] = far, ["map-far-side"] = bg2, ["map-far-edge"] = edge }
end

local function merge(...)
  local out = {}
  for _, part in ipairs({ ... }) do for key, value in pairs(part) do out[key] = value end end
  return out
end

-- Pads (UI kit windows): hull, bezel, screen and phosphor of each console.
local function pad(h1, h2, h3, ink, bezel, s1, s2, s3, ph, hi, dim, edge, glow, soft1, soft2)
  return { ["hull-1"] = h1, ["hull-2"] = h2, ["hull-3"] = h3, ["hull-ink"] = ink, bezel = bezel,
    ["scr-1"] = s1, ["scr-2"] = s2, ["scr-3"] = s3, ph = ph, ["ph-hi"] = hi, ["ph-dim"] = dim, ["ph-edge"] = edge,
    ["ph-glow"] = glow, ["soft-1"] = soft1, ["soft-2"] = soft2 }
end

local THEMES = {
  neutral = { label = "NEUTRAL", hw = "freighter", vars = NEUTRAL,
    pad = pad("#8d8778", "#6f6a5e", "#57534a", "#2a2822", "#2b2a27", "#1d2a14", "#0d140a", "#070a05",
      "#a8e86a", "#d8ffa8", "#6f9a4a", "#3f5a2a", "rgba(168,232,106,.45)", "#8ff06a", "#3fae3a") },
  empire = { label = "EMPIRE", clan = "The Galactic Empire", hw = "bridge", vars = merge(shade(NEUTRAL, {
    case = "#2A2E33", bar = "#1C1F23", panel = "#3A3F45", stroke = "#8A9098", ["stroke-lo"] = "#5C6168",
    edge = "#C9CCD1", well = "#121416", row = "#30343A", note = "#9AA0A8", paper = "#E3E6EA",
    cream = "#FFFFFF", amber = "#FF5A45", emote = "#FF8A7A",
    ["key-radius"] = "0px", ["box-radius"] = "0px",
    hull = "repeating-linear-gradient(0deg,#00000033 0 2px,transparent 2px 7px),linear-gradient(180deg,#33373D,#25292E)",
    title = "\"Share Tech Mono\",Consolas,monospace", ["title-track"] = "2px" }),
    screen("#2A0C0A", "#0A0303", "#7A2A22", "#FFD2CA", "#C0605A", "#FF5A45", "#FF8A7A", "#4A1410", "#200806", "#300A08", "#1E0806")),
    pad = pad("#6b7178", "#4b5057", "#33373d", "#e3e6ea", "#c9ccd1", "#241010", "#140808", "#070303",
      "#ff5a45", "#ffc2b8", "#a3392d", "#5a1f19", "rgba(255,90,69,.45)", "#ff7a66", "#c8281a") },
  republic = { label = "REPUBLIC", clan = "The Galactic Republic", hw = "senate", vars = merge(shade(NEUTRAL, {
    case = "#1E1418", bar = "#160E12", panel = "#2A1B22", stroke = "#8A4A66", ["stroke-lo"] = "#55304A",
    edge = "#C07A90", well = "#100A0D", row = "#24161D", note = "#C08090", paper = "#F7E6EA",
    cream = "#FFE0D6", amber = "#FF6F4B", emote = "#E58A9A",
    ["key-radius"] = "1px", ["box-radius"] = "0px",
    hull = "linear-gradient(135deg,#2A1A22 0%,#1A1015 60%,#241319 100%)",
    title = "\"Bruno Ace SC\",sans-serif", ["title-track"] = "1px" }),
    screen("#2A0E1E", "#0C0408", "#8A3A5C", "#FFE0E8", "#C07A90", "#FF6F4B", "#FFA38A", "#4A1830", "#200A14", "#30101E", "#200A14")),
    pad = pad("#b9a3ab", "#8f7680", "#6b5560", "#2a1820", "#3a2630", "#2a0e1e", "#14060e", "#080206",
      "#ff8a6a", "#ffd0c0", "#b05a50", "#5a2a30", "rgba(255,111,75,.45)", "#ff9a7a", "#d04a3a") },
  cis = { label = "CIS", clan = "Confederacy of Independent Systems", hw = "droid", vars = merge(shade(NEUTRAL, {
    case = "#17162A", bar = "#10101F", panel = "#232140", stroke = "#5F5A92", ["stroke-lo"] = "#403C66",
    edge = "#8E7F32", well = "#0C0B18", row = "#1D1B36", note = "#A89A50", paper = "#E6E0C2",
    cream = "#F2E6A8", amber = "#C9B15A", emote = "#B8A75A",
    ["key-radius"] = "0px", ["box-radius"] = "0px",
    hull = "repeating-linear-gradient(60deg,#FFFFFF06 0 2px,transparent 2px 12px),repeating-linear-gradient(-60deg,#FFFFFF06 0 2px,transparent 2px 12px),#17162A",
    title = "\"Share Tech Mono\",Consolas,monospace", ["title-track"] = "3px" }),
    screen("#16143A", "#06051A", "#5F5A92", "#F2E6A8", "#A89A50", "#C9B15A", "#F2E6A8", "#2A2660", "#100E2A", "#1A1840", "#100E2A")),
    pad = pad("#6c6890", "#4f4b72", "#3a3758", "#e6e0c2", "#2a2848", "#16143a", "#0c0b20", "#06051a",
      "#d8c46a", "#f2e6a8", "#8e7f32", "#3a3460", "rgba(201,177,90,.45)", "#e0cc70", "#8e7f32") },
  raiders = { label = "RAIDERS", clan = "Lorellian Raiders", hw = "scrap", vars = merge(shade(NEUTRAL, {
    case = "#1C1414", bar = "#140E0E", panel = "#2E2120", stroke = "#6E4A40", ["stroke-lo"] = "#4C3A3A",
    edge = "#8A6A5A", well = "#0F0A0A", row = "#261B1A", note = "#9A7060", paper = "#E8D2C8",
    cream = "#F2C8B8", amber = "#D04A3A", emote = "#C88070",
    ["key-radius"] = "2px 5px 1px 4px", ["box-radius"] = "3px 1px 4px 2px",
    hull = "radial-gradient(circle at 20% 30%,#5A2A1A33 0 8%,transparent 30%),radial-gradient(circle at 70% 80%,#3A1A1033 0 10%,transparent 35%),repeating-linear-gradient(12deg,#FFFFFF05 0 1px,transparent 1px 9px),#1C1414",
    title = "\"Share Tech Mono\",Consolas,monospace", ["title-track"] = "1px" }),
    screen("#2A1008", "#0C0403", "#7A3A28", "#FFD0B0", "#B07050", "#E06A3A", "#FFA070", "#4A1E10", "#200C06", "#301208", "#200C06")),
    pad = pad("#7a6a60", "#5c4c44", "#443630", "#f2d8c8", "#2e2220", "#2a1008", "#140806", "#080303",
      "#ff7a4a", "#ffc0a0", "#a04a30", "#5a2a1a", "rgba(224,106,58,.45)", "#ff8a5a", "#b03a20") },
  durafly = { label = "DURAFLY", clan = "Durafly", hw = "racer", vars = merge(shade(NEUTRAL, {
    case = "#1B1D20", bar = "#131517", panel = "#26292D", stroke = "#6A6F75", ["stroke-lo"] = "#45484D",
    edge = "#B1B5BA", well = "#0D0E10", row = "#202326", note = "#8A8D91", paper = "#EEF0F2",
    cream = "#FFFFFF", amber = "#E8EAEC", emote = "#B1B3B6",
    ["key-radius"] = "12px", ["box-radius"] = "10px",
    hull = "linear-gradient(160deg,#2A2D31 0%,#16181A 45%,#24272B 100%)",
    title = "\"Bruno Ace SC\",sans-serif", ["title-track"] = "2px" }),
    screen("#101820", "#04080C", "#5A6A78", "#F4F8FC", "#8A9AA8", "#C8D4DE", "#FFFFFF", "#1E2C38", "#0C141A", "#142028", "#0C141A")),
    pad = pad("#c8cbcf", "#a0a4a9", "#7c8086", "#1b1d20", "#2a2d31", "#101820", "#080c10", "#040608",
      "#e8f0f8", "#ffffff", "#8a9aa8", "#3a4652", "rgba(232,240,248,.4)", "#f0f4f8", "#9aa4ae") },
  jedi = { label = "JEDI ORDER", clan = "The Jedi Order", hw = "temple", vars = merge(shade(NEUTRAL, {
    case = "#1D1610", bar = "#15100B", panel = "#2B2118", stroke = "#70553B", ["stroke-lo"] = "#4C3926",
    edge = "#A07A50", well = "#100C08", row = "#251C14", note = "#A8784A", paper = "#EFE0C8",
    cream = "#F8E4C0", amber = "#C8763E", emote = "#B9794A",
    ["key-radius"] = "8px", ["box-radius"] = "8px",
    hull = "repeating-linear-gradient(92deg,#FFFFFF05 0 2px,transparent 2px 5px,#00000010 5px 9px),linear-gradient(180deg,#241A12,#18110B)",
    title = "Georgia,\"Times New Roman\",serif", ["title-track"] = "2px" }),
    screen("#1E2A2C", "#070C0C", "#4A6A66", "#E8F4E8", "#88A89A", "#9AD0C0", "#C8F0E0", "#24403C", "#0E1A18", "#142624", "#0E1A18")),
    pad = pad("#9a7a58", "#7a5c40", "#5c442e", "#f5e6cc", "#3a2a1a", "#1e2a2c", "#0e1616", "#060a0a",
      "#a8e0c8", "#e0fff0", "#5a8a78", "#2e4a42", "rgba(154,208,192,.45)", "#b8ecd8", "#5aa088") },
  merrsonn = { label = "MERR-SONN", clan = "Merr-Sonn Munitions", hw = "armory", vars = merge(shade(NEUTRAL, {
    case = "#141B16", bar = "#0E140F", panel = "#1E2A22", stroke = "#3F6B4F", ["stroke-lo"] = "#335640",
    edge = "#CBA44B", well = "#0A0F0B", row = "#19231C", note = "#8AA070", paper = "#E2E6C8",
    cream = "#EEE2A8", amber = "#CBA44B", emote = "#A9B56A",
    ["key-radius"] = "1px", ["box-radius"] = "0px",
    hull = "repeating-linear-gradient(0deg,#00000022 0 1px,transparent 1px 4px),#141B16",
    title = "Impact,\"Share Tech Mono\",sans-serif", ["title-track"] = "2px" }),
    screen("#14240E", "#050A04", "#4A6A3A", "#E8F0C0", "#8AA070", "#CBA44B", "#F0D880", "#24401A", "#0E1A0A", "#162810", "#0E1A0A")),
    pad = pad("#6a7a5a", "#4f5e42", "#3a4630", "#eee2a8", "#1e2a1a", "#14240e", "#0a1406", "#050a04",
      "#d8c060", "#f0e0a0", "#8a8040", "#3a4a2a", "rgba(203,164,75,.45)", "#e0c860", "#a08030") },
}

local ORDER = { "neutral", "empire", "republic", "cis", "raiders", "durafly", "jedi", "merrsonn" }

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
