-- Language use case (I18N-01). The player's choice is "auto", "en" or
-- "pt-BR"; auto follows the client locale a page reports (navigator.language),
-- kept with the choice so the next session starts in it.
-- Ports: load() -> { choice, detected } or nil; save(state) -> boolean;
-- detect(clientLocale) -> language; known(language) -> boolean;
-- t(key, vars) -> text (in the language just resolved).
-- Listeners hear the resolved language each time it changes.

-- The words lotj-lang takes, lower case.
local WORDS = { auto = "auto", en = "en", english = "en", ingles = "en", ["inglês"] = "en",
  pt = "pt-BR", ["pt-br"] = "pt-BR", portugues = "pt-BR", ["português"] = "pt-BR" }

local function new(ports)
  local saved = ports.load()
  if type(saved) ~= "table" then saved = {} end
  local choice = saved.choice
  if choice ~= "auto" and not ports.known(choice) then choice = "auto" end
  local detected = type(saved.detected) == "string" and ports.detect(saved.detected) or ports.detect(nil)
  local listeners = {}

  local function resolved()
    if choice == "auto" then return detected end
    return choice
  end

  local function store()
    return ports.save({ choice = choice, detected = detected }) ~= false
  end

  local function announce(before)
    local now = resolved()
    if now == before then return end
    for _, listener in ipairs(listeners) do listener(now) end
  end

  -- clientLocale(navigatorLanguage): a page reports the browser's locale.
  local function clientLocale(client)
    local lang = ports.detect(client)
    if lang == detected then return end
    local before = resolved()
    detected = lang
    store()
    announce(before)
  end

  -- set(choice): false + "unknown" for a language we do not ship;
  -- true + "unsaved" when storage refused the write.
  local function set(value)
    if value ~= "auto" and not ports.known(value) then return false, "unknown" end
    local before = resolved()
    choice = value
    local ok = store()
    announce(before)
    if not ok then return true, "unsaved" end
    return true
  end

  -- command("pt"): the lotj-lang text command; the lines to print.
  local function command(text)
    if type(text) == "table" then text = table.concat(text, " ") end
    local word = tostring(text or ""):match("^%s*(%S*)"):lower()
    if word == "" then return { ports.t("lang.show", { choice = choice, lang = resolved() }) } end
    local value = WORDS[word] or (word:match("^en[-_]") and "en") or (word:match("^pt[-_]") and "pt-BR")
    if not value then return { ports.t("lang.unknown", { word = word }) } end
    local _, reason = set(value)
    if reason == "unsaved" then return { ports.t("lang.unsaved", { lang = resolved() }) } end
    if value == "auto" then return { ports.t("lang.auto", { lang = resolved() }) } end
    return { ports.t("lang.set", { lang = resolved() }) }
  end

  return {
    choice = function() return choice end,
    resolved = resolved,
    clientLocale = clientLocale,
    set = set,
    command = command,
    onChange = function(listener) listeners[#listeners + 1] = listener end,
  }
end

return { new = new }
