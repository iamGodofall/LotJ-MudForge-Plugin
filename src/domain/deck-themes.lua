-- Deck themes: one console per Star Wars culture. Pure.
-- A theme is a whole console, not a recolour (docs/ui/README.md "Console per
-- theme", docs/ui/faction-themes.md): its hardware (`hw`: the deck's data-hw,
-- which reshapes keys, panels, hull, screens and titles), its colours, its
-- title typeface, its holo map screen and its pads (the UI kit windows).
-- Any player may pick any console; suggest(clan) proposes the one whose lore
-- a clan resembles. The LotJ clans seen live (2026-12-02, `clans`) map
-- directly: The Galactic Republic, Confederacy of Independent Systems,
-- Lorellian Raiders, Durafly, The Jedi Order, Merr-Sonn Munitions; "A
-- Neutral Government" is the neutral freighter.

local BASE = {
  case = "#26231F", bar = "#1A1815", panel = "#2F2C27", stroke = "#5C574E", ["stroke-lo"] = "#4A463F",
  edge = "#6B665C", well = "#14120F", row = "#2A2723", note = "#8A7A50", paper = "#E8D9B5",
  cream = "#FFE7B0", amber = "#F0B13A", emote = "#CFA45A",
  ["key-radius"] = "3px", ["box-radius"] = "2px",
  hull = "repeating-linear-gradient(90deg,#FFFFFF08 0 1px,transparent 1px 6px),#26231F",
  title = "\"Bruno Ace SC\",\"Share Tech Mono\",sans-serif", ["title-track"] = "0px",
  ["holo-bg1"] = "#0D2238", ["holo-bg2"] = "#03070C", ["holo-edge"] = "#3B6F92", ["holo-ink"] = "#E6F6FF",
  ["holo-dim"] = "#6FA8C8", ["holo-line"] = "#4FB8E8", ["holo-trail"] = "#D4F6FF", ["holo-glass"] = "#061624E6",
  ["holo-hi"] = "#6FD8FF", ["map-top"] = "#0E4560", ["map-edge"] = "#6FD8FF", ["map-edge-lo"] = "#2E7FA6",
  ["map-left"] = "#06273A", ["map-right"] = "#0A3550", ["map-hover"] = "#2B87B0", ["map-here"] = "#FFB22E",
  ["map-far-top"] = "#0A2536", ["map-far-side"] = "#051522", ["map-far-edge"] = "#2A5F7C",
}

local function merge(...)
  local out = {}
  for _, part in ipairs({ ... }) do for key, value in pairs(part) do out[key] = value end end
  return out
end

-- screen(bg1, bg2, edge, ink, dim, line, hi, top, left, right, far): the holo map tokens.
local function screen(bg1, bg2, edge, ink, dim, line, hi, top, left, right, far)
  return { ["holo-bg1"] = bg1, ["holo-bg2"] = bg2, ["holo-edge"] = edge, ["holo-ink"] = ink, ["holo-dim"] = dim,
    ["holo-line"] = line, ["holo-trail"] = ink, ["holo-glass"] = bg2 .. "E6", ["holo-hi"] = hi,
    ["map-top"] = top, ["map-edge"] = hi, ["map-edge-lo"] = edge, ["map-left"] = left, ["map-right"] = right,
    ["map-hover"] = line, ["map-far-top"] = far, ["map-far-side"] = bg2, ["map-far-edge"] = edge }
end

-- pad(...): the UI kit tokens of the console's pads.
local function pad(h1, h2, h3, ink, bezel, s1, s2, s3, ph, hi, dim, edge, glow, soft1, soft2)
  return { ["hull-1"] = h1, ["hull-2"] = h2, ["hull-3"] = h3, ["hull-ink"] = ink, bezel = bezel,
    ["scr-1"] = s1, ["scr-2"] = s2, ["scr-3"] = s3, ph = ph, ["ph-hi"] = hi, ["ph-dim"] = dim, ["ph-edge"] = edge,
    ["ph-glow"] = glow, ["soft-1"] = soft1, ["soft-2"] = soft2 }
end

local THEMES = {
  neutral = { label = "NEUTRAL", hw = "freighter", clans = { "A Neutral Government" },
    lore = "Corellian freighter: worn hull, analog switches, amber CRTs.",
    words = { "neutral", "smuggl", "freight", "corellia" }, hints = { "independent", "trader" },
    vars = BASE,
    pad = pad("#8d8778", "#6f6a5e", "#57534a", "#2a2822", "#2b2a27", "#1d2a14", "#0d140a", "#070a05",
      "#a8e86a", "#d8ffa8", "#6f9a4a", "#3f5a2a", "rgba(168,232,106,.45)", "#8ff06a", "#3fae3a") },

  republic = { label = "REPUBLIC", hw = "senate", clans = { "The Galactic Republic" },
    lore = "Clone Wars Republic: white hull, Republic red, blue holograms.",
    words = { "republic", "senate", "coruscant", "clone" },
    vars = merge(BASE, {
      case = "#1C1F26", bar = "#1A2030", panel = "#252A33", stroke = "#9AA3AF", ["stroke-lo"] = "#5D6672",
      edge = "#C8102E", well = "#12151B", row = "#20252E", note = "#8FA1B8", paper = "#F1F4F8",
      cream = "#FFFFFF", amber = "#C8102E", emote = "#7FB2E5",
      ["key-radius"] = "10px", ["box-radius"] = "10px",
      hull = "linear-gradient(180deg,#2A303A 0%,#1A1E25 100%)",
      title = "\"Michroma\",sans-serif", ["title-track"] = "1px" },
      screen("#0A2A4A", "#02101E", "#3E7FBF", "#E2F1FF", "#7FB2E5", "#5FB4FF", "#BFE3FF", "#123E66", "#081E33", "#0D2C4A", "#0A2036")),
    pad = pad("#e6e9ed", "#c3c8cf", "#9aa1aa", "#1c1f26", "#2a2f38", "#0a2a4a", "#061a30", "#020c18",
      "#7fc4ff", "#e2f1ff", "#4a86c2", "#1e4a75", "rgba(95,180,255,.45)", "#ff5a6e", "#c8102e") },

  jedi = { label = "JEDI ORDER", hw = "temple", clans = { "The Jedi Order" },
    lore = "Jedi Temple: sandstone and bronze, few controls, soft holocron light.",
    words = { "jedi", "temple", "order of", "light side", "guardian", "consular" },
    vars = merge(BASE, {
      case = "#2A2118", bar = "#3A2E21", panel = "#33281D", stroke = "#A08060", ["stroke-lo"] = "#6E5640",
      edge = "#C9A46A", well = "#1C160F", row = "#30261B", note = "#B89C76", paper = "#F2E6D0",
      cream = "#FFF2D6", amber = "#D9A55A", emote = "#9CC7E0",
      ["key-radius"] = "999px", ["box-radius"] = "14px",
      hull = "radial-gradient(ellipse at 50% 0%,#4A3A2860 0%,transparent 70%),repeating-linear-gradient(0deg,#00000014 0 1px,transparent 1px 22px),#2A2118",
      title = "\"Cinzel\",Georgia,serif", ["title-track"] = "3px" },
      screen("#14303A", "#060F12", "#4F8796", "#E6F7FF", "#8FBCCB", "#8ED3F0", "#D2F2FF", "#1C4450", "#0B1C22", "#122C34", "#0B1C22")),
    pad = pad("#c9b08a", "#a68c66", "#7d6648", "#2a2118", "#3a2e21", "#14303a", "#0c1e24", "#060f12",
      "#9ed8f0", "#e6f7ff", "#5a8ea0", "#2a4a54", "rgba(142,211,240,.45)", "#e8c48a", "#a87c3e") },

  cis = { label = "SEPARATIST", hw = "droid", clans = { "Confederacy of Independent Systems" },
    lore = "Separatist droid foundries: Geonosian curves, ochre plating, hex cells.",
    words = { "confederacy", "separatist", "trade federation", "techno union", "droid", "geonos", "banking clan" },
    vars = merge(BASE, {
      case = "#1E1A12", bar = "#2B2416", panel = "#2E2617", stroke = "#9C7A3A", ["stroke-lo"] = "#6A5428",
      edge = "#C89B3C", well = "#14110B", row = "#2A2315", note = "#A88C55", paper = "#EFE2C2",
      cream = "#FFE9B0", amber = "#E07B24", emote = "#C9A25A",
      ["key-radius"] = "0px", ["box-radius"] = "24px 4px 24px 4px",
      hull = "radial-gradient(circle at 10px 10px,#C89B3C14 0 4px,transparent 5px) 0 0/20px 18px,#1E1A12",
      title = "\"Audiowide\",sans-serif", ["title-track"] = "1px" },
      screen("#2E1A08", "#0E0703", "#8A5A24", "#FFE2B8", "#C98E4E", "#E07B24", "#FFB05A", "#4A2A0E", "#1E1006", "#2E1A0A", "#1E1006")),
    pad = pad("#a8874e", "#86693a", "#644e2a", "#1e1a12", "#2b2416", "#2e1a08", "#1a0e04", "#0e0703",
      "#ffa64a", "#ffe2b8", "#b0702e", "#5a3a14", "rgba(224,123,36,.45)", "#ffb05a", "#c0601a") },

  empire = { label = "EMPIRE", hw = "bridge", clans = {},
    lore = "Imperial bridge: gunmetal, square LED keys, hexagonal vector screens.",
    words = { "empire", "imperial", "moff", "stormtrooper", "isb" },
    vars = merge(BASE, {
      case = "#2A2E33", bar = "#1C1F23", panel = "#3A3F45", stroke = "#8A9098", ["stroke-lo"] = "#5C6168",
      edge = "#C9CCD1", well = "#121416", row = "#30343A", note = "#9AA0A8", paper = "#E3E6EA",
      cream = "#FFFFFF", amber = "#FF5A45", emote = "#FF8A7A",
      ["key-radius"] = "0px", ["box-radius"] = "0px",
      hull = "repeating-linear-gradient(0deg,#00000033 0 2px,transparent 2px 7px),linear-gradient(180deg,#33373D,#25292E)",
      title = "\"Orbitron\",sans-serif", ["title-track"] = "3px" },
      screen("#0E2414", "#030A05", "#2F6B3A", "#C8FFD2", "#5FAE6E", "#3CE06A", "#9CFFB2", "#13401F", "#06180B", "#0B2812", "#06180B")),
    pad = pad("#6b7178", "#4b5057", "#33373d", "#e3e6ea", "#c9ccd1", "#241010", "#140808", "#070303",
      "#ff5a45", "#ffc2b8", "#a3392d", "#5a1f19", "rgba(255,90,69,.45)", "#ff7a66", "#c8281a") },

  rebel = { label = "REBELLION", hw = "rebel", clans = {},
    lore = "Rebel fighters: battered grey, squadron stripes, green targeting CRTs.",
    words = { "rebel", "alliance", "resistance", "new republic", "freedom", "liberation" },
    vars = merge(BASE, {
      case = "#232425", bar = "#2E2F30", panel = "#2C2D2E", stroke = "#7A7C7E", ["stroke-lo"] = "#55575A",
      edge = "#E8891C", well = "#161718", row = "#28292A", note = "#9C9FA2", paper = "#E7E3DA",
      cream = "#FFF1D6", amber = "#E8891C", emote = "#D9B36A",
      ["key-radius"] = "2px", ["box-radius"] = "3px",
      hull = "repeating-linear-gradient(115deg,#FFFFFF05 0 3px,transparent 3px 40px),repeating-linear-gradient(0deg,#00000022 0 1px,transparent 1px 5px),#232425",
      title = "\"Saira Stencil One\",sans-serif", ["title-track"] = "2px" },
      screen("#082A10", "#020A04", "#2E7A3E", "#C6FFCF", "#5FB46E", "#46E66A", "#B2FFC2", "#0F4A1E", "#06200C", "#0A3214", "#06200C")),
    pad = pad("#9a9c9e", "#7a7c7e", "#5a5c5e", "#1e1f20", "#2e2f30", "#082a10", "#041806", "#020a04",
      "#6ef08a", "#c6ffcf", "#3a9a50", "#1e5a2a", "rgba(70,230,106,.45)", "#ffa640", "#d0701a") },

  mandalorian = { label = "MANDALORIAN", hw = "beskar", clans = {},
    lore = "Mandalorian clans: a beskar frame and screen rims, charcoal panels, clan red.",
    words = { "mandalor", "beskar", "death watch" }, hints = { "clan of", "house of", "bounty", "hunter" },
    vars = merge(BASE, {
      case = "#1A1C1F", bar = "#232629", panel = "#24272A", stroke = "#8E979F", ["stroke-lo"] = "#5B6268",
      edge = "#B8C2CA", well = "#14171A", row = "#262A2E", note = "#9AA3AB", paper = "#E6EBEF",
      cream = "#FFFFFF", amber = "#B3202A", emote = "#D0A060",
      ["key-radius"] = "8px 3px 8px 3px", ["box-radius"] = "18px 6px 18px 6px",
      hull = "radial-gradient(ellipse at 30% 20%,#2C3034 0%,#1A1C1F 55%,#121315 100%)",
      title = "\"Teko\",sans-serif", ["title-track"] = "2px" },
      screen("#2A0C0E", "#0C0304", "#7A2A30", "#FFD6D8", "#C06068", "#E04650", "#FF9AA0", "#4A1418", "#200608", "#300A0E", "#200608")),
    pad = pad("#aab3ba", "#87909a", "#646c74", "#14171a", "#2b2f33", "#2a0c0e", "#180608", "#0c0304",
      "#ff6a72", "#ffd6d8", "#a83a42", "#5a1a20", "rgba(224,70,80,.45)", "#e05a62", "#9a1a22") },

  hutt = { label = "HUTT CARTEL", hw = "palace", clans = {},
    lore = "Hutt palaces: gaudy gold, rounded arches, swamp green and spice brown.",
    words = { "hutt", "cartel", "kajidic", "spice", "tatooine", "nal hutta" },
    vars = merge(BASE, {
      case = "#1F1A10", bar = "#2E2614", panel = "#2C2414", stroke = "#B08A3A", ["stroke-lo"] = "#6E5A2A",
      edge = "#E0B44A", well = "#15110A", row = "#282010", note = "#A8944E", paper = "#F2E4BC",
      cream = "#FFE9A0", amber = "#E0B44A", emote = "#9DB05A",
      ["key-radius"] = "12px 12px 3px 3px", ["box-radius"] = "40px 40px 4px 4px",
      hull = "radial-gradient(circle at 50% 120%,#3A4A1A55 0%,transparent 60%),repeating-radial-gradient(circle at 50% 0%,#E0B44A08 0 2px,transparent 2px 14px),#1F1A10",
      title = "\"Marcellus SC\",serif", ["title-track"] = "2px" },
      screen("#1E2A0C", "#080C03", "#6A7A2A", "#F2F0C0", "#A8B060", "#C8D05A", "#F0F890", "#2E3E10", "#141C06", "#1E2A0A", "#141C06")),
    pad = pad("#c8a050", "#a07c30", "#785a20", "#1f1a10", "#3a2e14", "#1e2a0c", "#101806", "#080c03",
      "#d8e070", "#f2f0c0", "#8a9040", "#3e4a1a", "rgba(200,208,90,.45)", "#f0c860", "#b08020") },

  sith = { label = "SITH", hw = "sith", clans = {},
    lore = "Sith holdings: obsidian, crimson glow, sharp shards, ancient runes.",
    words = { "sith", "dark side", "darth", "inquisitor", "nightsister" },
    vars = merge(BASE, {
      case = "#0E0A0B", bar = "#140D0F", panel = "#171012", stroke = "#5A1A20", ["stroke-lo"] = "#3A1216",
      edge = "#B0141E", well = "#080506", row = "#150C0E", note = "#8A4A50", paper = "#E8D0D2",
      cream = "#FFD6D8", amber = "#E01E2A", emote = "#B85A62",
      ["key-radius"] = "0px", ["box-radius"] = "0px",
      hull = "linear-gradient(160deg,#1A0E10 0%,#0A0607 60%,#160A0C 100%)",
      title = "\"Cinzel\",serif", ["title-track"] = "4px" },
      screen("#2A0608", "#0A0203", "#6A1218", "#FFC8CC", "#B0444C", "#FF2A36", "#FF8890", "#400A0E", "#180405", "#260608", "#180405")),
    pad = pad("#3a2a2c", "#261a1c", "#160e10", "#e8d0d2", "#0e0a0b", "#2a0608", "#160304", "#0a0203",
      "#ff3a46", "#ffc8cc", "#9a1a22", "#4a0a10", "rgba(255,42,54,.5)", "#ff4a56", "#a0101a") },

  blacksun = { label = "BLACK SUN", hw = "syndicate", clans = {},
    lore = "Crime syndicates: black glass, neon green, a gold sun, thin clean lines.",
    words = { "black sun", "syndicate", "crimson dawn", "pyke", "crime", "underworld", "cartel" },
    vars = merge(BASE, {
      case = "#0B0E0C", bar = "#101412", panel = "#121714", stroke = "#2E5A3E", ["stroke-lo"] = "#1E3A28",
      edge = "#D4AF37", well = "#060807", row = "#111612", note = "#6E9A7E", paper = "#DDF2E4",
      cream = "#F4E7B0", amber = "#39FF88", emote = "#D4AF37",
      ["key-radius"] = "2px", ["box-radius"] = "2px",
      hull = "radial-gradient(circle at 100% 0%,#D4AF3714 0%,transparent 40%),#0B0E0C",
      title = "\"Oxanium\",sans-serif", ["title-track"] = "2px" },
      screen("#062014", "#020805", "#1E6A3E", "#C8FFE0", "#4EB07E", "#39FF88", "#A8FFD0", "#0A3A20", "#04160C", "#082A16", "#04160C")),
    pad = pad("#2a302c", "#1a201c", "#101410", "#ddf2e4", "#0b0e0c", "#062014", "#031009", "#020805",
      "#39ff88", "#c8ffe0", "#2a9a5a", "#145a32", "rgba(57,255,136,.45)", "#5aff9e", "#1aa050") },

  naboo = { label = "NABOO ROYAL", hw = "royal", clans = {},
    lore = "Royal Naboo: polished chrome, yellow livery, elegant curves.",
    words = { "naboo", "theed", "gungan" }, hints = { "royal", "queen", "king", "court" },
    vars = merge(BASE, {
      case = "#1A1D22", bar = "#2A2F36", panel = "#23272E", stroke = "#B8C0CA", ["stroke-lo"] = "#6A727C",
      edge = "#E8C547", well = "#111317", row = "#20242A", note = "#A0A8B2", paper = "#F2F4F6",
      cream = "#FFF6C8", amber = "#E8C547", emote = "#9EC4E8",
      ["key-radius"] = "999px", ["box-radius"] = "22px",
      hull = "linear-gradient(180deg,#2C3138 0%,#1A1D22 50%,#24282E 100%)",
      title = "\"Poiret One\",sans-serif", ["title-track"] = "3px" },
      screen("#0C2034", "#030A12", "#4A78A8", "#E6F2FF", "#8EB2D6", "#7FC2FF", "#CDE6FF", "#14385A", "#08182A", "#0E2A44", "#08182A")),
    pad = pad("#d4d9df", "#b0b6be", "#8a9099", "#1a1d22", "#e8c547", "#0c2034", "#061626", "#030a12",
      "#9ad0ff", "#e6f2ff", "#5a8ab8", "#24486e", "rgba(127,194,255,.45)", "#f2d65a", "#c8a020") },

  moncal = { label = "MON CALAMARI", hw = "reef", clans = {},
    lore = "Mon Cala cruisers: organic hulls, ocean blues, round porthole screens.",
    words = { "mon cal", "calamari", "dac", "quarren", "ocean" },
    vars = merge(BASE, {
      case = "#0E1C22", bar = "#132830", panel = "#12242C", stroke = "#3E8A96", ["stroke-lo"] = "#24555E",
      edge = "#5FC8C8", well = "#081216", row = "#112128", note = "#6FA8B0", paper = "#DDF4F4",
      cream = "#E8FFFB", amber = "#FF8A5C", emote = "#7FD8D0",
      ["key-radius"] = "16px 6px 16px 6px", ["box-radius"] = "36px 12px 36px 12px",
      hull = "radial-gradient(ellipse at 30% 20%,#2A7A8A22 0%,transparent 50%),radial-gradient(ellipse at 80% 80%,#1A5A6A22 0%,transparent 50%),#0E1C22",
      title = "\"Exo 2\",sans-serif", ["title-track"] = "1px" },
      screen("#06303A", "#021014", "#2E8A96", "#D8FFFA", "#6FC0C0", "#5FE0D8", "#B8FFF6", "#0C4A52", "#041E24", "#083238", "#041E24")),
    pad = pad("#4a8a94", "#346a72", "#244c52", "#e8fffb", "#132830", "#06303a", "#031a20", "#021014",
      "#6ff0e6", "#d8fffa", "#2e9a96", "#145a5e", "rgba(95,224,216,.45)", "#ff9a6c", "#d0603a") },

  firstorder = { label = "FIRST ORDER", hw = "order", clans = {},
    lore = "First Order: glossy black, stark white, thin red command lines.",
    words = { "first order", "supreme", "final order", "knights of ren" },
    vars = merge(BASE, {
      case = "#0A0A0B", bar = "#0F0F11", panel = "#111113", stroke = "#3A3A40", ["stroke-lo"] = "#26262A",
      edge = "#E0E0E4", well = "#050506", row = "#101012", note = "#8A8A92", paper = "#F4F4F6",
      cream = "#FFFFFF", amber = "#E3242B", emote = "#B0B0B8",
      ["key-radius"] = "0px", ["box-radius"] = "0px",
      hull = "linear-gradient(180deg,#121214 0%,#070708 100%)",
      title = "\"Rajdhani\",sans-serif", ["title-track"] = "4px" },
      screen("#140A0A", "#050303", "#5A2024", "#FFE0E2", "#B06064", "#E3242B", "#FF8A90", "#2A0E10", "#100506", "#1C0809", "#100506")),
    pad = pad("#2a2a2e", "#1a1a1e", "#0e0e10", "#f4f4f6", "#e0e0e4", "#140a0a", "#0a0505", "#050303",
      "#ff4a52", "#ffe0e2", "#a02a30", "#4a1014", "rgba(227,36,43,.45)", "#f0f0f4", "#9a9aa2") },

  raiders = { label = "PIRATES", hw = "scrap", clans = { "Lorellian Raiders" },
    lore = "Pirate and raider crews: patched scrap plates, bolts, rust red.",
    words = { "raider", "pirate", "marauder", "corsair", "brigand", "lorell" },
    vars = merge(BASE, {
      case = "#1C1414", bar = "#140E0E", panel = "#2E2120", stroke = "#6E4A40", ["stroke-lo"] = "#4C3A3A",
      edge = "#8A6A5A", well = "#0F0A0A", row = "#261B1A", note = "#9A7060", paper = "#E8D2C8",
      cream = "#F2C8B8", amber = "#D04A3A", emote = "#C88070",
      ["key-radius"] = "2px 5px 1px 4px", ["box-radius"] = "3px 1px 4px 2px",
      hull = "radial-gradient(circle at 20% 30%,#5A2A1A33 0 8%,transparent 30%),radial-gradient(circle at 70% 80%,#3A1A1033 0 10%,transparent 35%),repeating-linear-gradient(12deg,#FFFFFF05 0 1px,transparent 1px 9px),#1C1414",
      title = "\"Share Tech Mono\",Consolas,monospace", ["title-track"] = "1px" },
      screen("#2A1008", "#0C0403", "#7A3A28", "#FFD0B0", "#B07050", "#E06A3A", "#FFA070", "#4A1E10", "#200C06", "#301208", "#200C06")),
    pad = pad("#7a6a60", "#5c4c44", "#443630", "#f2d8c8", "#2e2220", "#2a1008", "#140806", "#080303",
      "#ff7a4a", "#ffc0a0", "#a04a30", "#5a2a1a", "rgba(224,106,58,.45)", "#ff8a5a", "#b03a20") },

  durafly = { label = "SHIPYARD", hw = "plasteel", clans = { "Durafly" },
    lore = "Big shipyards and engineering corps: white plasteel, panel seams, orange safety marks.",
    words = { "durafly", "kuat", "sienar", "incom", "czerka", "shipyards", "drive yards", "corellian engineering" },
    hints = { "corp", "industries", "enterprises", "engineering", "systems", "guild" },
    vars = merge(BASE, {
      case = "#B9BFC6", bar = "#D9DDE2", panel = "#C8CDD3", stroke = "#7C848D", ["stroke-lo"] = "#9AA2AA",
      edge = "#5C646C", well = "#14181C", row = "#1C2126", note = "#8E99A4", paper = "#E9EEF2",
      cream = "#FFFFFF", amber = "#E5671A", emote = "#9FC2DE",
      -- White plasteel round dark wells: a deep safety orange reads on both (UI-01 focus ring).
      ["focus-ring"] = "#B84A0C",
      ["key-radius"] = "4px", ["box-radius"] = "6px",
      hull = "repeating-linear-gradient(90deg,#00000014 0 1px,transparent 1px 120px),repeating-linear-gradient(0deg,#00000014 0 1px,transparent 1px 90px),linear-gradient(180deg,#C9CED4,#AEB5BD)",
      title = "\"Michroma\",sans-serif", ["title-track"] = "2px" },
      screen("#0C1E2C", "#03080D", "#4C7A9C", "#E4F2FF", "#8DB0CC", "#7CC0F0", "#CDE8FF", "#123650", "#08182A", "#0E2840", "#08182A")),
    pad = pad("#d9dde2", "#b9bfc6", "#8e969f", "#1c2126", "#5c646c", "#0c1e2c", "#06121c", "#03080d",
      "#8fd0ff", "#e4f2ff", "#4a86b8", "#1e4466", "rgba(124,192,240,.45)", "#ff8a40", "#c85410") },

  merrsonn = { label = "ARMS MAKER", hw = "armory", clans = { "Merr-Sonn Munitions" },
    lore = "Arms manufacturers: olive plate, hazard stripes, stencil marks.",
    words = { "munitions", "blastech", "merr-sonn", "arsenal" }, hints = { "arms", "armament", "weapons", "military" },
    vars = merge(BASE, {
      case = "#141B16", bar = "#0E140F", panel = "#1E2A22", stroke = "#3F6B4F", ["stroke-lo"] = "#335640",
      edge = "#CBA44B", well = "#0A0F0B", row = "#19231C", note = "#8AA070", paper = "#E2E6C8",
      cream = "#EEE2A8", amber = "#CBA44B", emote = "#A9B56A",
      ["key-radius"] = "1px", ["box-radius"] = "0px",
      hull = "repeating-linear-gradient(0deg,#00000022 0 1px,transparent 1px 4px),#141B16",
      title = "\"Russo One\",sans-serif", ["title-track"] = "2px" },
      screen("#14240E", "#050A04", "#4A6A3A", "#E8F0C0", "#8AA070", "#CBA44B", "#F0D880", "#24401A", "#0E1A0A", "#162810", "#0E1A0A")),
    pad = pad("#6a7a5a", "#4f5e42", "#3a4630", "#eee2a8", "#1e2a1a", "#14240e", "#0a1406", "#050a04",
      "#d8c060", "#f0e0a0", "#8a8040", "#3a4a2a", "rgba(203,164,75,.45)", "#e0c860", "#a08030") },
  mining = { label = "MINING", hw = "mining", clans = {},
    lore = "Mining guilds: oxidized iron, ochre dirt, bolted hatches, dusty amber screens.",
    words = { "mining", "miners", "mine ", "ore", "kessel", "excavat", "quarry", "drill", "extraction" },
    hints = { "minerals", "metals", "deep" },
    vars = merge(BASE, {
      case = "#2A1E15", bar = "#33251A", panel = "#3A2A1E", stroke = "#8A5A34", ["stroke-lo"] = "#5E3E26",
      edge = "#B8783E", well = "#16100B", row = "#2E2218", note = "#B08A62", paper = "#EFDCC0",
      cream = "#FFE2B0", amber = "#E8A53A", emote = "#C99A5A",
      ["key-radius"] = "2px", ["box-radius"] = "2px",
      hull = "radial-gradient(ellipse at 20% 110%,#6A3A1A66 0%,transparent 55%),radial-gradient(ellipse at 90% -10%,#4A2A1466 0%,transparent 50%),#2A1E15",
      title = "\"Staatliches\",\"Share Tech Mono\",sans-serif", ["title-track"] = "2px" },
      screen("#2A1A08", "#0C0703", "#8A5A24", "#FFE0B0", "#C8945A", "#E8A53A", "#FFC878", "#4A2E10", "#1E1206", "#2E1C0A", "#1E1206")),
    pad = pad("#8a6a4a", "#6a4e34", "#4a3624", "#efdcc0", "#33251a", "#2a1a08", "#160e04", "#0c0703",
      "#ffb84a", "#ffe0b0", "#a8702e", "#5a3a14", "rgba(232,165,58,.45)", "#f0b04a", "#a86a1a") },

  salvage = { label = "SALVAGE", hw = "salvage", clans = {},
    lore = "Shipbreakers and back-alley engineers: corroded steel, rain streaks, taped labels, work lights.",
    words = { "salvage", "scrap", "shipbreak", "junk", "breakers", "bracca" },
    hints = { "workshop", "garage", "mechanic", "repair", "chop shop", "smuggl" },
    vars = merge(BASE, {
      case = "#1E2321", bar = "#262C29", panel = "#2A302D", stroke = "#5E6A62", ["stroke-lo"] = "#454F49",
      edge = "#E0B020", well = "#121614", row = "#232926", note = "#8A9A8E", paper = "#DDE6DF",
      cream = "#FFF0B0", amber = "#E0B020", emote = "#7FB59A",
      ["key-radius"] = "1px", ["box-radius"] = "1px",
      hull = "repeating-linear-gradient(90deg,#6A3A1A1A 0 2px,transparent 2px 23px,#00000022 23px 24px,transparent 24px 61px),#1E2321",
      title = "\"Share Tech Mono\",Consolas,monospace", ["title-track"] = "1px" },
      screen("#0E2418", "#040B07", "#3E7A52", "#D2FFE0", "#6FB58A", "#5FE08A", "#B8FFD0", "#12402A", "#081C10", "#0C2E1A", "#081C10")),
    pad = pad("#6a746e", "#4e5752", "#38403b", "#dde6df", "#262c29", "#0e2418", "#08160e", "#040b07",
      "#6ff09a", "#d2ffe0", "#3a9a5e", "#1e5a34", "rgba(95,224,138,.45)", "#f0c030", "#a88010") },
}

-- Each corner's radius (r-tl, r-tr, r-br, r-bl, and the smallest, r-min), read
-- from box-radius as CSS reads its 1 to 4 values: inner boxes follow their
-- shell's corners from these (concentric corners, src/adapters/ui/lotj-deck.lua).
for _, theme in pairs(THEMES) do
  local r = {}
  for n in tostring(theme.vars["box-radius"] or "0px"):gmatch("(%d+)px") do r[#r + 1] = tonumber(n) end
  local a, b, c = r[1] or 0, r[2] or r[1] or 0, r[3] or r[1] or 0
  local corners = { a, b, c, r[4] or b }
  local least = math.min(corners[1], corners[2], corners[3], corners[4])
  for i, name in ipairs({ "r-tl", "r-tr", "r-br", "r-bl" }) do theme.vars[name] = corners[i] .. "px" end
  theme.vars["r-min"] = least .. "px"
  -- The keyboard focus ring (UI-01): the console's cream, unless it names its own
  -- (it must reach 3:1 against its panels, wells and bars).
  theme.vars["focus-ring"] = theme.vars["focus-ring"] or theme.vars.cream
end

-- The pads carry their console's holo map screen too (holo-*, map-*): the
-- floating holomap window (src/adapters/ui/lotj-holomap.lua) draws in it.
for _, theme in pairs(THEMES) do
  for key, value in pairs(theme.vars) do
    if key:match("^holo%-") or key:match("^map%-") then theme.pad[key] = value end
  end
end

-- List colours (UI-10): the deck's inventory, equipment and stats rows draw an
-- icon per item kind (src/domain/item-kind.lua) in its group's colour,
-- --kind-<group>. Each base hue is tinted 20% toward the console's accent
-- (--amber), so it belongs to the theme, then lightened (darkened on a light
-- row) until it reaches 3:1 on the row it sits on (WCAG non-text contrast).
local KIND_BASE = { arms = "#FF5E4D", wear = "#7FB6E6", supply = "#7BE08F", tech = "#5FD6E6", value = "#F7C948" }

local function rgb(hex)
  local r, g, b = tostring(hex):match("^#(%x%x)(%x%x)(%x%x)")
  return { tonumber(r, 16), tonumber(g, 16), tonumber(b, 16) }
end
local function toHex(c) return ("#%02X%02X%02X"):format(c[1], c[2], c[3]) end
local function mix(a, b, t)
  local out = {}
  for i = 1, 3 do out[i] = math.floor(a[i] + (b[i] - a[i]) * t + 0.5) end
  return out
end
local function luminance(c)
  local sum = { 0.2126, 0.7152, 0.0722 }
  local total = 0
  for i = 1, 3 do
    local v = c[i] / 255
    v = v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
    total = total + sum[i] * v
  end
  return total
end
-- contrast(a, b): the WCAG contrast ratio of two "#RRGGBB" colours.
local function contrast(a, b)
  local x, y = luminance(rgb(a)), luminance(rgb(b))
  if x < y then x, y = y, x end
  return (x + 0.05) / (y + 0.05)
end

local function kindColour(base, accent, row)
  local c = mix(rgb(base), rgb(accent), 0.2)
  local toward = luminance(rgb(row)) < 0.4 and { 255, 255, 255 } or { 0, 0, 0 }
  for _ = 1, 20 do
    if contrast(toHex(c), row) >= 3 then break end
    c = mix(c, toward, 0.15)
  end
  return toHex(c)
end

for _, theme in pairs(THEMES) do
  local vars = theme.vars
  for name, base in pairs(KIND_BASE) do vars["kind-" .. name] = kindColour(base, vars.amber, vars.row) end
  vars["kind-misc"] = kindColour(vars.note, vars.note, vars.row)
end

local ORDER = { "neutral", "republic", "jedi", "cis", "empire", "rebel", "mandalorian", "hutt", "sith",
  "blacksun", "naboo", "moncal", "firstorder", "raiders", "durafly", "merrsonn", "mining", "salvage" }

-- get(name): the theme (neutral when unknown).
local function get(name)
  return THEMES[name] or THEMES.neutral
end

local function norm(text) return (text:lower():gsub("^%s+", ""):gsub("%s+$", "")) end

-- id(name): the theme id for a name, id, label or a clan it was made for, or nil.
local function id(name)
  if type(name) ~= "string" then return nil end
  local wanted = norm(name)
  for _, key in ipairs(ORDER) do
    local theme = THEMES[key]
    if key == wanted or theme.label:lower() == wanted then return key end
    for _, clan in ipairs(theme.clans) do if clan:lower() == wanted then return key end end
  end
  return nil
end

-- suggest(clan): the console whose lore a clan's name resembles: a clan it
-- was made for, else a faction word in the name (`words`), else a generic
-- one (`hints`: "house of", "corp" ...), else neutral.
local function suggest(clan)
  if type(clan) ~= "string" or not clan:match("%S") then return "neutral" end
  local exact = id(clan)
  if exact then return exact end
  local name = norm(clan)
  for _, field in ipairs({ "words", "hints" }) do
    for _, key in ipairs(ORDER) do
      for _, word in ipairs(THEMES[key][field] or {}) do
        if name:find(word, 1, true) then return key end
      end
    end
  end
  return "neutral"
end

-- list(clan, t): { { id, label, lore, swatch, suggested } } in menu order; with
-- t(key, vars, default) (I18N-02) the name and lore by key: theme.<id>, theme.<id>.lore.
local function list(clan, t)
  local pick = clan and suggest(clan) or nil
  local out = {}
  for _, key in ipairs(ORDER) do
    local theme = THEMES[key]
    local label, lore = theme.label, theme.lore
    if t then label, lore = t("theme." .. key, nil, label), t("theme." .. key .. ".lore", nil, lore) end
    out[#out + 1] = { id = key, label = label, lore = lore,
      swatch = { theme.vars.case, theme.vars.amber, theme.vars["holo-line"] }, suggested = key == pick }
  end
  return out
end

-- mixHex(a, b, t): "#RRGGBB" a moved t (0..1) of the way to b.
local function mixHex(a, b, t) return toHex(mix(rgb(a), rgb(b), t)) end

return { get = get, id = id, list = list, suggest = suggest, ORDER = ORDER, contrast = contrast, mix = mixHex }
