-- I18N-04 through the fake host: in pt-BR typed free text goes to the RP LOG
-- page to be translated and reaches the game in English, in order; the page is
-- told to show game lines in Portuguese, with the fixed phrases.
local fake_host = dofile("tests/support/fake_host.lua")

local function mount(page)
  local host = fake_host.new()
  local posted, terminal = {}, nil
  rawset(host.env, "LotjHost", { mountTerminal = function(component)
    terminal = component
    component.attach(function(message) posted[#posted + 1] = message; return page end)
  end })
  host.loadPlugin()
  return host, terminal, posted
end

local function last(posted, event)
  for i = #posted, 1, -1 do if posted[i].event == event then return posted[i] end end
end

do -- typed in Portuguese, sent in English after the page answers
  local host, terminal, posted = mount(true)
  assert(last(posted, "term.tr") == nil or last(posted, "term.tr").on == false, "en: no translation")
  host.commands["lotj-lang"]("pt")
  local setup = last(posted, "term.tr")
  assert(setup.on == true and setup.phrases["Huh?"], "pt-BR: game lines in Portuguese, fixed phrases first")
  local listed = {}
  for _, term in ipairs(setup.terms.keep) do listed[term] = true end
  assert(listed.Jedi and listed.comlink and listed.hyperspace, "I18N-05: protected terms go with it")
  assert(setup.terms.pt["Império"] == "Empire" and setup.terms.chat.vc == "você", "the pt glossary and chat abbreviations")
  assert(setup.bergamot == false, "the offline translator is off until the player turns it on")
  host.commands["lotj-set"]("offline_translator on")
  setup = last(posted, "term.tr")
  assert(setup.on == true and setup.bergamot == true, "lotj-set offline_translator on: the page may download Bergamot")
  host.commands["lotj-set"]("offline_translator off")
  assert(last(posted, "term.tr").bergamot == false)
  local before = #host.sends
  assert(host.env.onCommand(host.session.id, "dizer Oi") == false)
  local ask = last(posted, "term.translate")
  assert(ask.text == "Oi" and ask.command == "say" and #host.sends == before, "nothing goes before the translation")
  assert(terminal.handle("term.translated", { id = ask.id, text = "Hi" }) == true)
  assert(host.sends[before + 1] == "say Hi", tostring(host.sends[before + 1]))
  -- the deck's command slot takes the same path
  terminal.handle("term.command", { text = "tell Ana tchau" })
  ask = last(posted, "term.translate")
  terminal.handle("term.translated", { id = ask.id, text = "bye" })
  assert(host.sends[#host.sends] == "tell Ana bye", tostring(host.sends[#host.sends]))
  -- a raw line and a state note
  assert(host.env.onCommand(host.session.id, "\\say Oi") == false and host.sends[#host.sends] == "say Oi")
  assert(terminal.handle("term.trState", { state = "download" }) == true)
  terminal.handle("term.ready", {})
  assert(last(posted, "term.tr").on == true, "a reloaded page is told again")
  host.commands["lotj-lang"]("en")
  assert(last(posted, "term.tr").on == false)
  assert(host.env.onCommand(host.session.id, "say Oi") == nil, "en: as typed")
  -- lotj-translate: a test that never reaches the game
  before = #host.sends
  host.commands["lotj-translate"]("dizer Oi")
  ask = last(posted, "term.translate")
  terminal.handle("term.translated", { id = ask.id, text = "Hi" })
  host.commands["lotj-translate"]("")
  assert(#host.sends == before, "a test sends nothing")
  print("PASS: Portuguese free text reaches the game in English, through the page")
end

do -- no RP LOG page: the text goes as written, with a notice
  local host = mount(nil)
  host.commands["lotj-lang"]("pt")
  assert(host.env.onCommand(host.session.id, "dizer Oi") == false)
  assert(host.sends[#host.sends] == "say Oi")
  print("PASS: with no page the text goes as written")
end
