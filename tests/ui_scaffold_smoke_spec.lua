-- Standalone Lua smoke for the two HTML widget modules. Host APIs are stubs;
-- this does not run MudForge, the plugin entry point, or the embedded JS.
local load_env = dofile("tests/support/load_env.lua")

local function load_widget(name, env)
  return load_env("src/adapters/ui/" .. name .. ".lua", setmetatable(env, { __index = _G }))()
end

local function expect_html(widget, property, html)
  assert(property == "content", widget .. ": expected initial content")
  assert(type(html) == "string" and html:match("^%s*<!DOCTYPE html>")
    and html:find("</html>", 1, true), widget .. ": expected an HTML document")
end

do
  local writes = 0
  local widget = load_widget("lotj-status-bar", {
    setWidgetProperty = function(id, property, html)
      assert(id == "status-test-id", "status bar wrote to the wrong widget")
      expect_html(id, property, html)
      writes = writes + 1
    end,
  })
  widget.init("status-test-id")
  assert(writes == 1, "status bar must set HTML content once on init")
  print("PASS: status bar initializes its HTML content")
end

do
  local writes, focus_calls = 0, 0
  local on_message, sent_message
  local message_count = 0
  local widget = load_widget("lotj-comms-hub", {
    setWidgetProperty = function(id, property, html)
      assert(id == "comms-test-id", "comms hub wrote to the wrong widget")
      assert(on_message, "the HTML receiver must be connected before the iframe loads")
      expect_html(id, property, html)
      writes = writes + 1
    end,
    registerWidgetEvent = function(id, event, callback)
      assert(id == "comms-test-id" and event == "luamsg", "wrong comms event registration")
      assert(not on_message and type(callback) == "function", "expected one comms message handler")
      on_message = callback
    end,
    sendWidgetMessage = function(id, message)
      assert(id == "comms-test-id", "comms hub sent to the wrong widget")
      sent_message = message
      message_count = message_count + 1
    end,
    focusPrompt = function()
      focus_calls = focus_calls + 1
    end,
  })
  widget.init("comms-test-id")
  assert(writes == 1 and on_message, "comms hub must set content and register a handler on init")

  local chat = { channel = "local", sender = "Pilot", text = "Hello" }
  widget.handleChatMessage(chat)
  assert(message_count == 0, "chat must wait for the HTML bridge")
  widget.resetHistory()
  widget.handleChatMessage(chat)
  on_message({ event = "ready" })
  assert(message_count == 1 and sent_message.msg == chat, "ready must flush pending chat once")
  -- UI-16: every ready is a fresh page (a reload, or the deck page that holds the pad): it gets the history again.
  on_message({ event = "ready" })
  assert(message_count == 2 and sent_message.msg == chat, "a reloaded page gets the chat history again")
  assert(writes == 1 and focus_calls == 0, "ready must not reset content or refocus the prompt")
  on_message({ event = "tabClick", tab = "local" })
  assert(focus_calls == 1, "a tab click must request prompt focus")

  widget.handleChatMessage(chat)
  assert(sent_message and sent_message.event == "chatMessage" and sent_message.msg == chat,
    "comms hub must forward the chat payload")
  widget.resetHistory()
  assert(sent_message.event == "chatReset", "a fresh connection must reset visible history")
  print("PASS: comms hub initializes HTML, handles tab focus requests, and forwards chat")
end

do
  -- The hub gets the kit's own scrollbars: the kit's scroll CSS before its first
  -- </style>, the LotjScroll script before </body>, and its channel tabs marked.
  local html
  local widget = load_widget("lotj-comms-hub", {
    setWidgetProperty = function(_, _, content) html = content end,
    registerWidgetEvent = function() end,
  })
  widget.init("comms-test-id", nil, { css = "/*SCROLL-CSS*/", script = "<script>/*SCROLL-JS*/</script>" })
  local css, style = html:find("/*SCROLL-CSS*/", 1, true), html:find("</style>", 1, true)
  local js, body = html:find("/*SCROLL-JS*/", 1, true), html:find("</body>", 1, true)
  assert(css and css < style, "the scroll CSS goes into the hub's stylesheet")
  assert(js and js < body and js > html:find("ready", 1, true), "the scroll script runs after the hub's own")
  assert(html:find('class="tab-content active" data-scroll id="tab-all"', 1, true), "channel tabs are scroll boxes")
  local kit = load_widget("lotj-ui-kit", {})
  assert(kit.scroll.script:match("^<script>// Our own scrollbars") and kit.scroll.script:find("var LotjScroll", 1, true)
    and kit.scroll.script:match("</script>$"), "the kit hands out its LotjScroll script")
  assert(kit.scroll.css:find(".os-theme-lotj", 1, true) and kit.page({ body = "" }):find(".os-theme-lotj", 1, true),
    "kit pages carry the scrollbar theme")
  print("PASS: the comms hub carries the kit's scrollbars")
end
