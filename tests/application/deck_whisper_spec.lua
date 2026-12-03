-- DECK-21 · whispers (src/application/deck.lua): TELL ▸ on a name adds a
-- "TELL <NAME>" command-bar mode and an "@NAME" RP LOG tab, opens that tab
-- and selects that mode. Nothing is sent: the player types the message.
local rules = dofile("src/domain/deck.lua")
local app = dofile("src/application/deck.lua")

do
  assert(rules.partner("Rojan").id == "tell:rojan" and rules.partner(" Rojan ").name == "Rojan")
  assert(rules.partner("You → Rojan").name == "Rojan", "your own tell: the one you told")
  assert(rules.partner("Q'Del").id == "tell:q'del" and rules.partner("Ana-Lu").id == "tell:ana-lu")
  assert(rules.partner("a tall Twi'lek") == nil and rules.partner("") == nil and rules.partner(nil) == nil)
  assert(rules.partner("R2D2") == nil and rules.partner("x\"y") == nil, "only a name: letters, ' and -")
  assert(rules.channel("tell:rojan") == "tell:rojan" and rules.channel("tell:") == "all" and rules.channel("tell:a b") == "all")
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
  assert(deck.whisper("Rojan") == true and #sent == 0, "a whisper sends nothing")
  local view = last("view").view
  local mode = find(view.modes, "tell:rojan")
  assert(#view.modes == base + 1 and mode.label == "TELL ROJAN" and mode.prefix == "tell Rojan ")
  local tab = find(view.filters, "tell:rojan")
  assert(tab.label == "@ROJAN" and tab.active and view.channel == "tell:rojan" and tab.color == "blue")
  assert(tab.tip == "Tells with Rojan: click to whisper", "the tab says what it is")
  assert(last("mode").id == "tell:rojan", "the TELL ROJAN mode is chosen")
  assert(deck.whisper("rojan") == true and #last("view").view.modes == base + 1, "one mode per person")
  assert(deck.whisper("a tall Twi'lek") == false and deck.whisper(nil) == false)
  print("PASS: TELL ▸ adds the person's mode and tab and opens them")
end

do
  deck.selectChannel("all")
  assert(last("view").view.channel == "all")
  local before = #published
  deck.selectChannel("tell:rojan")
  assert(last("view").view.channel == "tell:rojan" and last("mode").id == "tell:rojan", "their tab picks their mode again")
  assert(#published > before)
  deck.selectChannel("tell:nobody")
  assert(last("view").view.channel == "all", "an unknown person's tab is ALL")
  print("PASS: the person's tab makes TELL <NAME> the bar's mode")
end

do
  deck.selectChannel("clan")
  deck.chat({ channel = "tell", sender = "Rojan", text = "On my way." }, 21)
  local tag = last("tag")
  assert(tag.id == 21 and tag.channel == "tell" and tag.with == "rojan", "their tells carry who it is with")
  assert(find(last("view").view.filters, "tell:rojan").label == "@ROJAN·1", "unread on their tab")
  deck.chat({ channel = "tell", sender = "You → Rojan", text = "Hurry." }, 22)
  assert(last("tag").with == "rojan")
  deck.chat({ channel = "tell", sender = "Walldo", text = "hi" }, 23)
  assert(last("tag").with == "walldo" and find(last("view").view.filters, "tell:walldo") == nil, "no tab until you whisper")
  deck.chat({ channel = "local", sender = "Rojan", text = "hi" }, 24)
  assert(last("tag").with == nil, "only tells")
  deck.selectChannel("tell:rojan")
  assert(find(last("view").view.filters, "tell:rojan").label == "@ROJAN", "read once open")
  deck.chat({ channel = "tell", sender = "Rojan", text = "here" }, 25)
  assert(find(last("view").view.filters, "tell:rojan").label == "@ROJAN", "the open tab stays read")
  print("PASS: tells are tagged with the person and counted on their tab")
end

do
  for _, name in ipairs({ "Ana", "Bo", "Cy", "Di" }) do deck.whisper(name) end
  local view = last("view").view
  assert(find(view.filters, "tell:rojan") == nil and find(view.modes, "tell:rojan") == nil, "at most four: the oldest goes")
  assert(find(view.filters, "tell:di").active and find(view.modes, "tell:ana"))
  deck.selectChannel("tell:ana")
  deck.whisper("Rojan")
  view = last("view").view
  assert(find(view.filters, "tell:ana") == nil and view.channel == "tell:rojan")
  print("PASS: the last four people whispered keep a tab")
end

do -- the LOOKING AT panel's TELL ▸ whispers to the person looked at
  deck.key("tell", "Telestrial")
  assert(last("view").view.channel == "tell:telestrial" and last("mode").id == "tell:telestrial" and #sent == 0)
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
  d.whisper("Rojan")
  assert(find(views[#views].filters, "tell:rojan").tip == "Tells com Rojan: clique para sussurrar")
  print("PASS: the @NAME tab's tip speaks pt-BR")
end
