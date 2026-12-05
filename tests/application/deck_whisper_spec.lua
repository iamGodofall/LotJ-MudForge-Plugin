-- DECK-21 · whispers (src/application/deck.lua): TELL ▸ on a name adds a
-- "TELL <NAME>" command-bar mode and an "@NAME" RP LOG tab, opens that tab
-- and selects that mode. Nothing is sent: the player types the message.
local rules = dofile("src/domain/deck.lua")
local app = dofile("src/application/deck.lua")

do
  assert(rules.partner("Arlo").id == "tell:arlo" and rules.partner(" Arlo ").name == "Arlo")
  assert(rules.partner("You → Arlo").name == "Arlo", "your own tell: the one you told")
  assert(rules.partner("Q'Vin").id == "tell:q'vin" and rules.partner("Ana-Lu").id == "tell:ana-lu")
  assert(rules.partner("a tall Twi'lek") == nil and rules.partner("") == nil and rules.partner(nil) == nil)
  assert(rules.partner("R2D2") == nil and rules.partner("x\"y") == nil, "only a name: letters, ' and -")
  assert(rules.channel("tell:arlo") == "tell:arlo" and rules.channel("tell:") == "all" and rules.channel("tell:a b") == "all")
  print("PASS: a whisper partner is one plain name")
end

local published, sent = {}, {}
local deck = app.new({
  rules = rules,
  publish = function(message) published[#published + 1] = message end,
  send = function(command) sent[#sent + 1] = command; return true end,
})
local function last(event)
  for i = #published, 1, -1 do if published[i].event == event then return published[i] end end
end
local function find(list, id)
  for i, item in ipairs(list) do if item.id == id then return item, i end end
end

do
  deck.ready()
  local base = #last("view").view.modes
  assert(deck.whisper("Arlo") == true and #sent == 0, "a whisper sends nothing")
  local view = last("view").view
  local mode = find(view.modes, "tell:arlo")
  assert(#view.modes == base + 1 and mode.label == "TELL ARLO" and mode.prefix == "tell Arlo ")
  local tab = find(view.filters, "tell:arlo")
  assert(tab.label == "@ARLO" and tab.active and view.channel == "tell:arlo" and tab.color == "blue")
  assert(tab.tip == "Tells with Arlo: click to whisper", "the tab says what it is")
  assert(last("mode").id == "tell:arlo", "the TELL ARLO mode is chosen")
  assert(deck.whisper("arlo") == true and #last("view").view.modes == base + 1, "one mode per person")
  assert(deck.whisper("a tall Twi'lek") == false and deck.whisper(nil) == false)
  print("PASS: TELL ▸ adds the person's mode and tab and opens them")
end

do
  deck.selectChannel("all")
  assert(last("view").view.channel == "all")
  local before = #published
  deck.selectChannel("tell:arlo")
  assert(last("view").view.channel == "tell:arlo" and last("mode").id == "tell:arlo", "their tab picks their mode again")
  assert(#published > before)
  deck.selectChannel("tell:nobody")
  assert(last("view").view.channel == "all", "an unknown person's tab is ALL")
  print("PASS: the person's tab makes TELL <NAME> the bar's mode")
end

do
  deck.selectChannel("clan")
  deck.chat({ channel = "tell", sender = "Arlo", text = "On my way." }, 21)
  local tag = last("tag")
  assert(tag.id == 21 and tag.channel == "tell" and tag.with == "arlo", "their tells carry who it is with")
  assert(find(last("view").view.filters, "tell:arlo").label == "@ARLO·1", "unread on their tab")
  deck.chat({ channel = "tell", sender = "You → Arlo", text = "Hurry." }, 22)
  assert(last("tag").with == "arlo")
  deck.chat({ channel = "tell", sender = "Brannoc", text = "hi" }, 23)
  assert(last("tag").with == "brannoc" and find(last("view").view.filters, "tell:brannoc") == nil, "no tab until you whisper")
  deck.chat({ channel = "local", sender = "Arlo", text = "hi" }, 24)
  assert(last("tag").with == nil, "only tells")
  deck.selectChannel("tell:arlo")
  assert(find(last("view").view.filters, "tell:arlo").label == "@ARLO", "read once open")
  deck.chat({ channel = "tell", sender = "Arlo", text = "here" }, 25)
  assert(find(last("view").view.filters, "tell:arlo").label == "@ARLO", "the open tab stays read")
  print("PASS: tells are tagged with the person and counted on their tab")
end

do
  for _, name in ipairs({ "Ana", "Bo", "Cy", "Di" }) do deck.whisper(name) end
  local view = last("view").view
  assert(find(view.filters, "tell:arlo") == nil and find(view.modes, "tell:arlo") == nil, "at most four: the oldest goes")
  assert(find(view.filters, "tell:di").active and find(view.modes, "tell:ana"))
  deck.selectChannel("tell:ana")
  deck.whisper("Arlo")
  view = last("view").view
  assert(find(view.filters, "tell:ana") == nil and view.channel == "tell:arlo")
  print("PASS: the last four people whispered keep a tab")
end

do -- the LOOKING AT panel's TELL ▸ whispers to the person looked at
  deck.key("tell", "Mirelith")
  assert(last("view").view.channel == "tell:mirelith" and last("mode").id == "tell:mirelith" and #sent == 0)
  assert(deck.key("tell") == true and last("prefill").text == "tell ", "no name: the bare prefill")
  print("PASS: TELL ▸ on LOOKING AT whispers too")
end

do -- the @NAME tab's tip in pt-BR
  local i18n = dofile("src/domain/i18n.lua")
  local tr = i18n.new({ locales = { en = dofile("src/domain/locale-en.lua"), ["pt-BR"] = dofile("src/domain/locale-pt-BR.lua") },
    interpolate = dofile("src/domain/i18n-interpolate.lua") })
  tr.setLocale("pt-BR")
  local views = {}
  local d = app.new({ rules = rules, t = tr.t, publish = function(m) if m.event == "view" then views[#views + 1] = m.view end end,
    send = function() return true end })
  d.whisper("Arlo")
  assert(find(views[#views].filters, "tell:arlo").tip == "Tells com Arlo: clique para sussurrar")
  print("PASS: the @NAME tab's tip speaks pt-BR")
end
