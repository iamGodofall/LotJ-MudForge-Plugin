-- Holocron window through the fake host (ONB-03).
local fake_host = dofile("tests/support/fake_host.lua")

do -- frameless kit window; offline help; aurebesh switch; dock
  local host = fake_host.new({ connected = false })
  host.loadPlugin()
  local widget = assert(host.widgets["lotj-holocron"])
  -- UI-16: a pad inside the deck page.
  assert(widget.hosted == true and widget.properties.content:find("var LotjUi", 1, true))
  host.post("lotj-holocron", "topic", { index = 1 })
  host.post("lotj-holocron", "help", {})
  assert(#host.sends == 0 and host.last("lotj-holocron", "offline"), "offline sends nothing")
  host.post("lotj-holocron", "unknown", {})
  host.commands["lotj-holocron"]()
  assert(widget.visible == true and host.last("lotj-holocron", "topic").detail.index == 1, "no argument keeps the topic")
  host.post("lotj-holocron", "window", { action = "dock" })
  host.commands["lotj-set"]("aurebesh off")
  assert(host.last("lotj-holocron", "script").on == false, "the Aurebesh switch reaches the Holocron")
  print("PASS: Holocron window, offline help, dock and Aurebesh")
end

do -- widget creation can fail
  local host = fake_host.new({ failWidget = { ["lotj-holocron"] = true }, tables = { ["lotj-settings"] = { deck = false } } })
  host.loadPlugin()
  assert(host.widgets["lotj-holocron"] == nil and host.commands["lotj-holocron"] == nil)
  print("PASS: no Holocron when the widget cannot be created")
end
