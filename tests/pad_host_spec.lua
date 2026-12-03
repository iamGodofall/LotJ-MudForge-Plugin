-- UI-16 · the pads float inside the deck like its CHARACTER panel
-- (src/adapters/ui/lotj-pad-host.lua): open, toggle, ✕, persistence, reload,
-- menus and the MudForge fallback, through the real entry point.
local fake_host = dofile("tests/support/fake_host.lua")
local D = "lotj-deck"

local function padMessages(host, op, pad)
  local found = {}
  for _, m in ipairs(host.messages[D] or {}) do
    if m.event == "pad" and (op == nil or m.op == op) and (pad == nil or m.pad == pad) then found[#found + 1] = m end
  end
  return found
end
local function lastPad(host, op, pad)
  local list = padMessages(host, op, pad)
  return list[#list]
end

do -- the deck page carries the pads' panels and their narrow layout
  local host = fake_host.new()
  host.loadPlugin()
  local content = host.widgets[D].properties.content
  assert(content:find("var LotjPads", 1, true) < content:find("RP LOG rows", 1, true), "LotjPads before the deck script")
  assert(content:find(".lotj-pad{position:fixed;z-index:31", 1, true), "pads float above the CHARACTER panel (30)")
  assert(content:find("@media (max-width:720px){.lotj-pad{left:0!important;width:100vw!important}}", 1, true),
    "a phone opens a pad full width")
  for _, call in ipairs(host.calls) do
    if call[1] == "createWidget" then
      for _, pad in ipairs({ "lotj-datapad", "lotj-holocron", "lotj-comms", "lotj-navigation", "lotj-holomap",
        "lotj-station-console", "lotj-tutorial" }) do
        assert(call[2].name ~= pad, pad .. " is not a MudForge widget")
      end
    end
  end
  print("PASS: the deck page hosts the pads; none is a MudForge widget")
end

do -- toggle: the dock keys open and close a pad; its page goes once; ✕ closes it
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  assert(#padMessages(host) == 0, "nothing opens by itself")
  host.post(D, "dock", { id = "datapad" })
  local open = assert(lastPad(host, "open", "lotj-datapad"), "DP opens the Datapad")
  assert(open.html:find("var LotjUi", 1, true) and open.title and open.rect.w == 600 and open.rect.h == 470,
    "its own kit page, at its own size")
  assert(host.widgets["lotj-datapad"].visible == true)
  host.post(D, "dock", { id = "datapad" })
  assert(lastPad(host, "hide", "lotj-datapad") and host.widgets["lotj-datapad"].visible == false, "DP again closes it")
  host.post(D, "dock", { id = "datapad" })
  assert(lastPad(host, "open", "lotj-datapad").html == nil, "the page is already in the deck: it only shows")
  host.post(D, "pad", { pad = "lotj-datapad", kind = "send", event = "window", data = { action = "off" } })
  assert(host.widgets["lotj-datapad"].visible == false, "✕ closes it")
  host.post(D, "pad", { pad = "lotj-datapad", kind = "send", event = "window", data = { action = "dock" } })
  host.commands["lotj-datapad"]()
  assert(host.widgets["lotj-datapad"].visible == true, "the command opens it")
  host.post(D, "pad", { pad = "lotj-datapad", kind = "send", event = "window", data = { action = "dock" } })
  assert(host.widgets["lotj-datapad"].visible == false, "[_] DOCK hides it: the deck's DP key brings it back")
  -- HELP and CM toggle the Holocron and the Comms Hub the same way.
  for _, pair in ipairs({ { "help", "lotj-holocron" }, { "comms", "lotj-comms" } }) do
    host.post(D, "dock", { id = pair[1] })
    assert(host.widgets[pair[2]].visible == true and lastPad(host, "open", pair[2]), pair[1] .. " opens " .. pair[2])
    host.post(D, "dock", { id = pair[1] })
    assert(host.widgets[pair[2]].visible == false, pair[1] .. " again closes it")
  end
  host.post(D, "pad", { pad = "lotj-comms", kind = "send", event = "ready", data = {} })
  print("PASS: dock keys toggle the pads, ✕ and [_] close them, the page goes once")
end

do -- the pad's page talks to its module through the deck; messages wait for its page
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  local before = #padMessages(host, "post")
  host.post(D, "pad", { pad = "lotj-datapad", kind = "send", event = "ready", data = {} })
  assert(host.last("lotj-datapad", "slot").slot == 1, "the datapad answers its page")
  assert(#padMessages(host, "post") == before, "a closed pad's page is not in the deck: nothing goes")
  host.post(D, "dock", { id = "datapad" })
  host.post(D, "pad", { pad = "lotj-datapad", kind = "send", event = "ready", data = {} })
  local post = lastPad(host, "post", "lotj-datapad")
  assert(post and post.message.event == "slot", "an open pad gets its messages through the deck")
  host.post(D, "pad", { pad = "lotj-datapad", kind = "send", event = "command", data = { action = "view", args = {} } })
  assert(host.sends[#host.sends] == "datamem view 1", "its keys send through the use case")
  host.post(D, "pad", { pad = "lotj-datapad", kind = "send", event = "locale", data = { lang = "pt-BR" } })
  assert(host.post(D, "pad", { pad = "nope", kind = "send" }) == nil)
  host.post(D, "pad", "bad")
  print("PASS: a pad's page and module talk through the deck")
end

do -- persistence: where the player leaves a pad is where it opens, after a reload too
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.post(D, "pad", { pad = "lotj-holocron", kind = "rect", rect = { x = 300, y = 90, w = 500, h = 380 } })
  local saved = host.tables["lotj-pads"]["lotj-holocron"]
  assert(saved.x == 300 and saved.y == 90 and saved.w == 500 and saved.h == 380, "saved per world")
  host.post(D, "pad", { pad = "lotj-holocron", kind = "rect", rect = { x = "a" } })
  assert(host.tables["lotj-pads"]["lotj-holocron"].x == 300, "a bad rect changes nothing")
  host.post(D, "dock", { id = "help" })
  local rect = lastPad(host, "open", "lotj-holocron").rect
  assert(rect.x == 300 and rect.y == 90 and rect.w == 500 and rect.h == 380, "opens where it was left")
  local next = fake_host.new({ tables = { ["lotj-pads"] = host.tables["lotj-pads"] } })
  next.loadPlugin()
  next.post(D, "ready", {})
  next.post(D, "dock", { id = "help" })
  rect = lastPad(next, "open", "lotj-holocron").rect
  assert(rect.x == 300 and rect.w == 500, "the next session remembers it")
  local bad = fake_host.new({ tables = { ["lotj-pads"] = "x" } })
  bad.loadPlugin()
  bad.post(D, "ready", {})
  bad.post(D, "dock", { id = "help" })
  assert(lastPad(bad, "open", "lotj-holocron").rect.w == 640, "a broken table opens it at its own size")
  print("PASS: a pad's place and size are remembered")
end

do -- a reloaded deck page gets the open pads back, page included; off: nothing is sent
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.post(D, "dock", { id = "datapad" })
  local count = #padMessages(host, "open", "lotj-datapad")
  host.post(D, "ready", {})
  local again = padMessages(host, "open", "lotj-datapad")
  assert(#again == count + 1 and again[#again].html, "the reloaded page gets the pad and its page again")
  assert(#padMessages(host, "open", "lotj-holocron") == 0, "closed pads stay closed")
  -- A new skin redraws the hub's page: it goes again the next time it opens.
  host.commands["lotj-layout"]("theme empire")
  host.post(D, "dock", { id = "comms" })
  assert(lastPad(host, "open", "lotj-comms").html:find("lotj-grip", 1, true), "the hub's page, in its skin")
  host.commands["lotj-layout"]("theme neutral")
  assert(lastPad(host, "open", "lotj-comms").html, "an open hub gets its new page at once")
  host.commands["lotj-layout"]("off")
  local sent = #padMessages(host)
  host.post(D, "dock", { id = "help" })
  assert(#padMessages(host) == sent and host.widgets["lotj-holocron"].visible == true,
    "the deck is off: the pad waits for it")
  print("PASS: a reloaded deck page gets its open pads back")
end

do -- the parts layout: the pads float in the RP LOG part
  local host = fake_host.new()
  host.loadPlugin()
  host.commands["lotj-layout"]("parts")
  local log = "lotj-part-log"
  host.post(log, "ready", {})
  host.post(D, "dock", { id = "datapad" })
  local found
  for _, m in ipairs(host.messages[log] or {}) do if m.event == "pad" and m.op == "open" then found = m end end
  assert(found and found.pad == "lotj-datapad", "the RP LOG part holds the pad")
  host.post("lotj-part-top", "ready", {})
  print("PASS: with the parts the pads float in the RP LOG part")
end

do -- a pad's menu answers through the deck; ids that are not pads go to MudForge
  local host = fake_host.new()
  host.loadPlugin()
  local picked
  host.events["lotj-navigation"].menuselect = function(choice) picked = choice end
  host.events[D].menuselect({ id = "pad:lotj-navigation:jump", value = 3 })
  assert(picked.id == "jump" and picked.value == 3, "the menu's choice reaches the pad")
  host.events["lotj-navigation"].menuselect = nil
  host.events[D].menuselect({ id = "pad:lotj-navigation:x" })
  host.events[D].menuselect({ id = "pad:nope:x" })
  local padHost = host.env.loadModule("src/adapters/ui/lotj-pad-host.lua")
  local pads = padHost.create({ kit = {} })
  local w = pads.widgets
  assert(w.createWidget({ name = "plain" }) == "plain" and pads.has("plain"))
  w.moveWidget("plain", 1, 2)
  w.resizeWidget("plain", 1, 2)
  assert(w.getWidgetProperty("plain", "visible") == false and w.getWidgetProperty("plain", "title") == nil)
  w.showWidget("plain")
  w.setWidgetProperty("plain", "content", "<p>")
  assert(pads.menu("bad") == false and pads.handle({ pad = "plain", kind = "send", event = "x" }) == true)
  -- Not a pad: MudForge's own call.
  w.setWidgetProperty("lotj-status-bar", "content", "x")
  w.showWidget("lotj-status-bar", true)
  w.hideWidget("lotj-status-bar")
  w.sendWidgetMessage("lotj-status-bar", { event = "x" })
  w.registerWidgetEvent("lotj-status-bar", "x", function() end)
  w.moveWidget("lotj-status-bar", 1, 2)
  w.resizeWidget("lotj-status-bar", 1, 2)
  assert(w.getWidgetProperty("lotj-status-bar", "content") == "x" and host.last("lotj-status-bar", "x"))
  print("PASS: pad menus route back to their pad; other ids reach MudForge")
end

do -- a kit pad keeps its kit handle: theme, script, position, relabel
  local host = fake_host.new()
  host.loadPlugin()
  local padHost = host.env.loadModule("src/adapters/ui/lotj-pad-host.lua")
  local kit = host.env.loadModule("src/adapters/ui/lotj-ui-kit.lua")
  local pads = padHost.create({ kit = kit, target = function() return D end })
  local handle = pads.window({ name = "w", title = "W", position = { x = 5, y = 6 }, size = { width = 300, height = 200 },
    body = "", visible = true })
  assert(handle.visible() == true and handle.position() == 5)
  handle.theme("empire")
  handle.script(false)
  handle.hide()
  assert(handle.visible() == false)
  handle.show()
  handle.post({ event = "x" })
  assert(host.last("w", "theme").vars.ph == "#ff5a45" and host.last("w", "script").on == false and host.last("w", "x"))
  local detected
  kit.language({ lang = function() return "en" end, strings = function() return {} end,
    t = function(key) return key end, detected = function(lang) detected = lang end })
  host.events.w.luamsg({ event = "locale", data = { lang = "pt-BR" } })
  assert(detected == "pt-BR", "the page's locale reaches the language setting")
  kit.relabel()
  assert(host.last("w", "i18n"), "a language change relabels the pad")
  host.events.w.luamsg("bad")
  host.events.w.luamsg({ event = "window", data = "x" })
  local native = kit.window({ name = "n", title = "N", position = { x = 1, y = 2 }, size = { width = 9, height = 9 }, body = "" })
  native.show()
  assert(native.visible() == true)
  native.hide()
  assert(native.visible() == false)
  print("PASS: a pad keeps the kit window's handle")
end

do -- without the deck every pad is still a MudForge widget, moved by its Lua grip
  local host = fake_host.new({ tables = { ["lotj-settings"] = { deck = false } } })
  host.loadPlugin()
  for _, name in ipairs({ "lotj-comms", "lotj-navigation", "lotj-datapad" }) do
    local made
    for _, call in ipairs(host.calls) do if call[1] == "createWidget" and call[2].name == name then made = true end end
    assert(made and not host.widgets[name].hosted, name .. " is a MudForge widget without the deck")
  end
  host.post("lotj-datapad", "locale", { lang = "pt-BR" })
  local moved = #host.moves
  host.post("lotj-comms", "grip", { dx = 5, dy = 5 })
  host.post("lotj-navigation", "grip", { dx = 5, dy = 5 })
  assert(#host.moves == moved, "the plain console skin has no strip: nothing moves")
  print("PASS: without the deck the pads stay MudForge widgets")
end

do -- live 2026-12-03: the ◈ DECK key stays a MudForge widget, shown while the deck is off
  local host = fake_host.new()
  host.loadPlugin()
  local made
  for _, call in ipairs(host.calls) do if call[1] == "createWidget" and call[2].name == "lotj-deck-icon" then made = call[2] end end
  assert(made and not host.widgets["lotj-deck-icon"].hosted, "the DECK key is a MudForge widget, not a pad")
  assert(host.widgets["lotj-deck-icon"].visible == false, "hidden while the deck is on")
  host.post(D, "layout", { mode = "off" })
  assert(host.widgets["lotj-deck-icon"].visible == true, "◱ MUDFORGE shows the ◈ DECK key")
  host.post("lotj-deck-icon", "deck", {})
  assert(host.widgets["lotj-deck-icon"].visible == false and host.widgets[D].visible == true, "◈ DECK brings the deck back")
  local off = fake_host.new({ tables = { ["lotj-layout"] = { layout = "off" } } })
  off.loadPlugin()
  assert(off.widgets["lotj-deck-icon"].visible == true, "a session that starts with the deck off shows the key")
  print("PASS: the ◈ DECK key is a MudForge widget and shows with the deck off")
end

do -- live 2026-12-03: the Comms Hub pad gets the chat history and names itself in its head
  local host = fake_host.new()
  host.loadPlugin()
  host.post(D, "ready", {})
  host.gmcp("Char.Vitals", { hp = 1 })
  host.line("(OOC) Ana: hi all")
  host.line("CommNet 1 [Bob]: hello there")
  host.post(D, "dock", { id = "comms" })
  local open = lastPad(host, "open", "lotj-comms")
  assert(open.html:find('<div id="lotj-grip-title" data-grip data-t="launcher.comms.title">', 1, true),
    "the hub's name in its head, a grip too")
  host.post(D, "pad", { pad = "lotj-comms", kind = "send", event = "ready", data = {} })
  local chats = {}
  for _, m in ipairs(padMessages(host, "post", "lotj-comms")) do
    if m.message.event == "chatMessage" then chats[#chats + 1] = m.message.msg.channel end
  end
  assert(#chats == 2 and chats[1] == "ooc" and chats[2] == "commnet", "the pad's page gets the lines said before it opened")
  host.line("(OOC) Ana: again")
  assert(lastPad(host, "post", "lotj-comms").message.msg.text == "again", "and the new ones")
  host.post(D, "station", { id = "nav" })
  assert(lastPad(host, "open", "lotj-navigation").html:find('data-grip data-t="nav.window"', 1, true), "Navigation names itself too")
  print("PASS: the Comms Hub pad gets its chat history and a title")
end

do -- live 2026-12-03: no broken data-t attribute in the datapad (a key showed raw markup)
  local source = io.open("src/adapters/ui/lotj-datapad.lua"):read("*a")
  assert(not source:find("data-t= ", 1, true) and not source:find('""', 1, true), "every attribute is well formed")
  print("PASS: the datapad's keys have well-formed labels")
end
