-- Data backlog use case (DATA-02): with the player's consent, notes the items
-- and ship models seen that the plugin's data does not know, and turns the
-- list into pre-filled GitHub issue links the player opens and submits.
-- Nothing is noted or sent without consent; refusing or revoking it clears
-- the list and costs nothing else. Consent is the data_reports setting.
--
-- ports:
--   rules       src/domain/data-backlog.lua
--   version     plugin version, written in the report
--   load()      -> { asked, entries } or nil; save(state) -> boolean
--   consent()   -> boolean (the data_reports setting)
--   setConsent(on) changes the setting; the root calls consentChanged(on) back
--   known(kind, name) -> true when the plugin's data has it (optional)
--   locale()    -> "en" or "pt-BR"
--   print(text) a line in the terminal
--   link(label, action, hint) a clickable line (a command or an https URL)

local YES = { yes = true, on = true, sim = true }
local NO = { no = true, off = true, ["não"] = true, nao = true }

local function new(ports)
  local rules = ports.rules
  local saved = ports.load()
  saved = type(saved) == "table" and saved or {}
  local state = { asked = saved.asked == true, entries = {} }
  if type(saved.entries) == "table" then
    for _, entry in ipairs(saved.entries) do rules.add(state.entries, entry) end
  end
  local seen = {}

  local function say(key) ports.print(rules.message(ports.locale(), key)) end
  local function save() ports.save({ asked = state.asked, entries = state.entries }) end

  local function note(entry)
    if ports.consent() ~= true then return false end
    return rules.add(state.entries, entry, ports.known)
  end

  local api = {}

  -- start(): the consent question on first install, once, in the interface language.
  function api.start()
    if state.asked or ports.consent() == true then return false end
    local prompt = rules.prompt(ports.locale())
    for _, text in ipairs(prompt.lines) do ports.print(text) end
    ports.link(prompt.yes.label, prompt.yes.action, prompt.later)
    ports.link(prompt.no.label, prompt.no.action, prompt.later)
    state.asked = true
    save()
    return true
  end

  -- consentChanged(on): the data_reports setting changed (command, AUTO panel or lotj-set).
  function api.consentChanged(on)
    state.asked = true
    if not on then state.entries = {} end
    save()
    say(on and "on" or "off")
  end

  function api.room(packet) seen = rules.where(packet) end

  -- character(view): the CHARACTER panel's inventory and equipment lists.
  function api.character(view)
    if type(view) ~= "table" or ports.consent() ~= true then return end
    local added = false
    for _, source in ipairs({ "inventory", "equipment" }) do
      local list = type(view[source]) == "table" and view[source] or {}
      for _, found in ipairs(list) do added = note(rules.item(found, source, seen)) or added end
    end
    if added then save() end
  end

  -- line(text): a radar row names a ship model.
  function api.line(text)
    if ports.consent() ~= true then return end
    local model = rules.shipModel(text)
    if model and note(rules.ship(model, "radar", seen)) then save() end
  end

  function api.count() return #state.entries end

  local COMMANDS = {}
  function COMMANDS.list()
    if #state.entries == 0 then return say("empty") end
    for _, entry in ipairs(state.entries) do ports.print(rules.line(entry)) end
  end
  function COMMANDS.send()
    if ports.consent() ~= true then return say("consent") end
    local links = rules.issueLinks(state.entries, ports.version)
    if #links == 0 then return say("empty") end
    say("send")
    for _, link in ipairs(links) do ports.link(link.label, link.url, rules.ISSUES) end
  end
  function COMMANDS.clear()
    state.entries = {}
    save()
    say("cleared")
  end

  -- command(args): lotj-data [on | off | list | send | clear].
  function api.command(args)
    if type(args) == "table" then args = table.concat(args, " ") end
    local word = tostring(args or ""):match("^%s*(%S*)"):lower()
    if word == "" then
      return ports.print(rules.message(ports.locale(), "status"):format(ports.consent() == true and "on" or "off", #state.entries))
    end
    if YES[word] then return ports.setConsent(true) end
    if NO[word] then return ports.setConsent(false) end
    if COMMANDS[word] then return COMMANDS[word]() end
    say("unknown")
  end

  return api
end

return { new = new }
