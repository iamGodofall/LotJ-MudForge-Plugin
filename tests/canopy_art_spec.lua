-- ART-01: a console whose canopy has painted art (assets/art/canopy, scripts/ui/embed_canopy_art.py)
-- shows it over the sky, and its SVG frame steps aside. Every theme's console is painted.
local art = dofile("src/adapters/ui/lotj-canopy-art.lua")
assert(type(art.parts) == "number" and art.parts >= 1, "the CSS comes in parts")
local parts = {}
for n = 1, art.parts do
  parts[n] = dofile("src/adapters/ui/lotj-canopy-art-" .. n .. ".lua")
  assert(type(parts[n]) == "string" and #parts[n] < 1000000, "part " .. n .. ": CSS under MudForge's 1 MB module limit")
end
art.css = table.concat(parts)
local cockpit = dofile("src/adapters/ui/lotj-cockpit.lua")

assert(cockpit.markup:find('<div class="cp-art" aria-hidden="true"></div>', 1, true), "the canopy has an art layer")
local sky = cockpit.markup:find('class="cp-sky"', 1, true)
local layer = cockpit.markup:find('class="cp-art"', 1, true)
local frame = cockpit.markup:find('class="cp-frame"', 1, true)
assert(sky < layer and layer < frame, "the art sits between the sky and the SVG frame")
assert(cockpit.css:find(".cp-art{position:absolute;inset:0;z-index:1;pointer-events:none;", 1, true),
  "the art is the frame's layer: under the reticle, the contacts and the HUD")
print("PASS: the canopy has an art layer under the reticle")

assert(type(art.hw) == "table", "the module lists the consoles it paints")
assert(art.hw[1] == "freighter", "the neutral freighter is painted first")
for _, hw in ipairs(art.hw) do
  local pattern = '[data-hw="' .. hw .. '"] .cp-art{background-image:url("data:image/webp;base64,'
  assert(art.css:find(pattern, 1, true), hw .. ": its painting")
  assert(art.css:find('[data-hw="' .. hw .. '"] .cp-frame{display:none}', 1, true), hw .. ": no SVG frame over it")
end
assert(not art.css:find('[data-hw="unpainted"]', 1, true), "a console without art keeps its SVG frame")
print("PASS: painted consoles hide their SVG frame, the others keep it")

local themes = dofile("src/domain/deck-themes.lua")
local painted = {}
for _, hw in ipairs(art.hw) do painted[hw] = true end
for _, key in ipairs(themes.ORDER) do
  local hw = themes.get(key).hw
  assert(painted[hw], key .. ": its console " .. hw .. " has a painted canopy")
end
print("PASS: every theme's console has a painted canopy")
