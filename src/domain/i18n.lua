-- i18n rules (I18N-01): locale tables and t(key, vars). Pure: no host calls.
-- A locale table maps a dotted key to text or to a plural table
-- { one = ..., other = ... } chosen by vars.count. Text is interpolated by
-- kikito's i18n.lua interpolate (src/domain/i18n-interpolate.lua, injected):
-- "%{name}" takes vars.name. A key the current locale lacks falls back to en,
-- and an unknown key shows its default (text a domain catalog keeps in
-- English, such as a tutorial step) or else itself.

local DEFAULT = "en"
local CACHE_MAX = 2000

-- plural(lang, n): CLDR cardinal rules for the locales we ship. pt (and so
-- pt-BR) is one for 0 and 1 (i = 0..1); en is one for 1 only.
local function plural(lang, n)
  n = math.abs(tonumber(n) or 0)
  if tostring(lang):match("^pt") then
    return (n == 0 or n == 1) and "one" or "other"
  end
  return n == 1 and "one" or "other"
end

-- detect(clientLocale): pt-BR for any Portuguese locale ("pt", "pt-BR",
-- "pt_PT"), en otherwise (no locale, or one we do not ship).
local function detect(client)
  if type(client) == "string" and client:lower():match("^pt") then return "pt-BR" end
  return DEFAULT
end

-- missing(base, other): the keys of base that other lacks, sorted.
local function missing(base, other)
  local list = {}
  for key in pairs(base) do
    if other[key] == nil then list[#list + 1] = key end
  end
  table.sort(list)
  return list
end

-- placeholders(locale): key -> set of the %{names} its text uses.
local function placeholders(locale)
  local out = {}
  for key, entry in pairs(locale) do
    local names = {}
    local texts = type(entry) == "table" and { entry.one, entry.other } or { entry }
    for _, text in ipairs(texts) do
      for name in tostring(text):gmatch("%%{%s*([%w_]+)%s*}") do names[name] = true end
    end
    out[key] = names
  end
  return out
end

-- new({ locales = { en = {...}, ["pt-BR"] = {...} }, interpolate = fn })
local function new(options)
  local locales, interpolate = options.locales, options.interpolate
  local current = DEFAULT

  local function lookup(key)
    local value = locales[current][key]
    if value == nil then value = locales[DEFAULT][key] end
    return value
  end

  -- PERF-02: t() runs for every deck key on every view. A result is kept per
  -- call (key, default and the values) until the locale changes; at most
  -- CACHE_MAX results, then the cache starts over.
  local cache, cached = {}, 0
  local function cacheKey(key, vars, default)
    local parts = {}
    if vars then
      for name, v in pairs(vars) do
        local kind = type(v)
        if kind ~= "string" and kind ~= "number" and kind ~= "boolean" then return nil end
        parts[#parts + 1] = tostring(name) .. "=" .. tostring(v)
      end
      table.sort(parts)
    end
    return tostring(key) .. "" .. (default == nil and "" or tostring(default)) .. "" .. table.concat(parts, "")
  end

  local function compute(key, vars, default)
    vars = vars or {}
    local value = lookup(key)
    if value == nil then value = default end
    if value == nil then return key end
    if type(value) == "table" then
      value = value[plural(current, vars.count)] or value.other
    end
    if type(value) == "string" and not value:find("%", 1, true) then return value end
    return (interpolate(value, vars))
  end

  local function t(key, vars, default)
    local id = cacheKey(key, vars, default)
    if id == nil then return compute(key, vars, default) end
    local hit = cache[id]
    if hit ~= nil then return hit end
    hit = compute(key, vars, default)
    if cached >= CACHE_MAX then cache, cached = {}, 0 end
    cache[id], cached = hit, cached + 1
    return hit
  end

  local function known(lang) return locales[lang] ~= nil end

  local function setLocale(lang)
    if not known(lang) then return false end
    if lang ~= current then cache, cached = {}, 0 end
    current = lang
    return true
  end

  -- strings(): the current locale over en, as one flat copy (for the pages).
  local function strings()
    local out = {}
    for key, value in pairs(locales[DEFAULT]) do out[key] = value end
    for key, value in pairs(locales[current]) do out[key] = value end
    return out
  end

  return { t = t, known = known, setLocale = setLocale, strings = strings,
    locale = function() return current end }
end

return { new = new, detect = detect, plural = plural, missing = missing, placeholders = placeholders, DEFAULT = DEFAULT }
