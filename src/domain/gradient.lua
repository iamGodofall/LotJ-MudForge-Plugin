-- Colour gradients (UTIL-07): a port of the upstream lotj-mudlet-ui
-- src/scripts/lotj-gradient/lotj-gradient.lua and its gradient/cgradient
-- aliases. Pure. Each character gets the game's 24-bit colour code "&#rrggbb",
-- blended across two or more colours in rgb (linear light), hsv or lab space.
-- Colours are "#rrggbb" or a three-digit xterm-256 code ("196"); upstream reads
-- Mudlet's colour table for those, here the standard xterm palette is used.

local function clamp(v, lo, hi) return math.min(hi, math.max(lo, v)) end

local function xterm(code)
  local base = {
    { 0, 0, 0 }, { 128, 0, 0 }, { 0, 128, 0 }, { 128, 128, 0 }, { 0, 0, 128 }, { 128, 0, 128 }, { 0, 128, 128 }, { 192, 192, 192 },
    { 128, 128, 128 }, { 255, 0, 0 }, { 0, 255, 0 }, { 255, 255, 0 }, { 0, 0, 255 }, { 255, 0, 255 }, { 0, 255, 255 }, { 255, 255, 255 },
  }
  if code < 16 then return { base[code + 1][1], base[code + 1][2], base[code + 1][3] } end
  if code >= 232 then
    local v = 8 + (code - 232) * 10
    return { v, v, v }
  end
  local levels = { 0, 95, 135, 175, 215, 255 }
  local n = code - 16
  return { levels[math.floor(n / 36) + 1], levels[math.floor(n / 6) % 6 + 1], levels[n % 6 + 1] }
end

-- color("#ff0000" | "196"): { r, g, b } or nil.
local function color(token)
  if type(token) ~= "string" then return nil end
  local hex = token:match("^#(%x%x%x%x%x%x)$")
  if hex then return { tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16) } end
  local code = tonumber(token:match("^(%d%d%d)$") or "")
  if code and code <= 255 then return xterm(code) end
  return nil
end

local GAMMA = 2.2
local function toLinear(c)
  c = c / 255
  return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ GAMMA
end
local function toSrgb(c)
  c = clamp(c, 0, 1)
  local v = c <= 0.0031308 and c * 12.92 or 1.055 * (c ^ (1 / GAMMA)) - 0.055
  return clamp(math.floor(v * 255 + 0.5), 0, 255)
end

local function rgbToHsv(r, g, b)
  r, g, b = r / 255, g / 255, b / 255
  local maxv, minv = math.max(r, g, b), math.min(r, g, b)
  local d, h = maxv - minv, 0
  if d ~= 0 and maxv == r then h = ((g - b) / d) % 6
  elseif d ~= 0 and maxv == g then h = ((b - r) / d) + 2
  elseif d ~= 0 then h = ((r - g) / d) + 4 end
  return h * 60, maxv == 0 and 0 or d / maxv, maxv
end

local function hsvToRgb(h, s, v)
  h = h % 360
  local c = v * s
  local x = c * (1 - math.abs((h / 60) % 2 - 1))
  local m = v - c
  local sector = math.floor(h / 60)
  local rgb = ({ { c, x, 0 }, { x, c, 0 }, { 0, c, x }, { 0, x, c }, { x, 0, c }, { c, 0, x } })[sector + 1]
  return clamp(math.floor((rgb[1] + m) * 255 + 0.5), 0, 255), clamp(math.floor((rgb[2] + m) * 255 + 0.5), 0, 255),
    clamp(math.floor((rgb[3] + m) * 255 + 0.5), 0, 255)
end

local function labF(t) return t > 0.008856 and t ^ (1 / 3) or (7.787 * t + 16 / 116) end
local function rgbToLab(r, g, b)
  r, g, b = toLinear(r), toLinear(g), toLinear(b)
  local x = (r * 0.4124 + g * 0.3576 + b * 0.1805) / 0.95047
  local y = r * 0.2126 + g * 0.7152 + b * 0.0722
  local z = (r * 0.0193 + g * 0.1192 + b * 0.9505) / 1.08883
  local fx, fy, fz = labF(x), labF(y), labF(z)
  return 116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)
end
local function labInverse(t) return t ^ 3 > 0.008856 and t ^ 3 or (t - 16 / 116) / 7.787 end
local function labToRgb(L, a, b)
  local fy = (L + 16) / 116
  local x, y, z = labInverse(fy + a / 500) * 0.95047, labInverse(fy), labInverse(fy - b / 200) * 1.08883
  return toSrgb(3.2406 * x - 1.5372 * y - 0.4986 * z), toSrgb(-0.9689 * x + 1.8758 * y + 0.0415 * z),
    toSrgb(0.0557 * x - 0.2040 * y + 1.0570 * z)
end

local function mix(c1, c2, t, mode)
  if mode == "hsv" then
    local h1, s1, v1 = rgbToHsv(c1[1], c1[2], c1[3])
    local h2, s2, v2 = rgbToHsv(c2[1], c2[2], c2[3])
    return { hsvToRgb(h1 + (h2 - h1) * t, s1 + (s2 - s1) * t, v1 + (v2 - v1) * t) }
  elseif mode == "lab" then
    local l1, a1, b1 = rgbToLab(c1[1], c1[2], c1[3])
    local l2, a2, b2 = rgbToLab(c2[1], c2[2], c2[3])
    return { labToRgb(l1 + (l2 - l1) * t, a1 + (a2 - a1) * t, b1 + (b2 - b1) * t) }
  end
  local out = {}
  for i = 1, 3 do
    local l1, l2 = toLinear(c1[i]), toLinear(c2[i])
    out[i] = toSrgb(l1 + (l2 - l1) * t)
  end
  return out
end

-- render(text, granularity, mode, colors): the coded string, one colour per
-- `granularity` characters. One step uses the first colour (upstream divides by zero there).
local function render(text, granularity, mode, colors)
  granularity = math.max(1, math.floor(tonumber(granularity) or 1))
  local steps = math.ceil(#text / granularity)
  local segments = #colors - 1
  local out, step = {}, 0
  for i = 1, #text do
    step = math.floor((i - 1) / granularity) + 1
    local pos = steps > 1 and (step - 1) / (steps - 1) or 0
    local seg = math.min(segments, math.floor(pos * segments) + 1)
    local c = mix(colors[seg], colors[seg + 1], pos * segments - (seg - 1), mode)
    out[#out + 1] = ("&#%02x%02x%02x"):format(c[1], c[2], c[3]) .. text:sub(i, i)
  end
  return table.concat(out)
end

-- parse('"text" [granularity] [rgb|hsv|lab] #color #color ...'): the same
-- arguments as the upstream alias regex, which tries a leading number as the
-- granularity first and, when that leaves fewer than two colours, as a colour.
-- Returns options or nil, reason.
local function read(words, first, text)
  local options, i = { text = text, granularity = 1, mode = "rgb", colors = {} }, first
  if words[i] == "rgb" or words[i] == "hsv" or words[i] == "lab" then options.mode, i = words[i], i + 1 end
  for index = i, #words do
    local c = color(words[index])
    if not c then return nil, "color" end
    options.colors[#options.colors + 1] = c
  end
  if #options.colors < 2 then return nil, "colors" end
  return options
end

local function parse(args)
  local text, rest = tostring(args or ""):match('^%s*"(.*)"(.*)$')
  if not text or text == "" then return nil, "text" end
  local words = {}
  for word in rest:gmatch("%S+") do words[#words + 1] = word end
  local number = words[1] and words[1]:match("^%d+$") and tonumber(words[1])
  local options = number and read(words, 2, text)
  if options then
    options.granularity = number
    return options
  end
  return read(words, 1, text)
end

return { color = color, render = render, parse = parse }
