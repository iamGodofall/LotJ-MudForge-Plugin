-- Tutorial window through the fake host (ONB-01).
local fake_host = dofile("tests/support/fake_host.lua")

do -- frameless kit window, OFF keeps the tutorial for the next load, Aurebesh switch
  local host = fake_host.new()
  host.loadPlugin()
  local widget = assert(host.widgets["lotj-tutorial"])
  assert(widget.hosted == true and widget.properties.content:find("var LotjUi", 1, true), "UI-16: a pad inside the deck")
  assert(widget.visible == false, "closed until the player opens it")
  host.commands["lotj-tutorial"]()
  host.post("lotj-tutorial", "window", { action = "off" })
  assert(widget.visible == false and host.tables["lotj-tutorial"].status == "active")
  host.post("lotj-tutorial", "next", {})
  host.post("lotj-tutorial", "prev", {})
  host.post("lotj-tutorial", "unknown", {})
  assert(host.last("lotj-tutorial", "step").step.index == 1)
  host.commands["lotj-set"]("aurebesh off")
  assert(host.last("lotj-tutorial", "script").on == false)
  print("PASS: tutorial window, OFF and Aurebesh")
end

do -- the plugin step opens the console, datapad and Holocron
  local host = fake_host.new({ tables = { ["lotj-tutorial"] = { status = "active", step = 7 } } })
  host.loadPlugin()
  host.post("lotj-tutorial", "window", { action = "dock" })
  host.commands["lotj-tutorial"]()
  assert(host.widgets["lotj-tutorial"].visible == true, "the command undocks and shows it")
  for index, name in ipairs({ "lotj-station-console", "lotj-datapad", "lotj-holocron" }) do
    host.post("lotj-tutorial", "act", { index = index })
    assert(host.widgets[name].visible == true, name .. " opens")
  end
  print("PASS: the plugin step opens each window")
end

do -- widget creation can fail
  local host = fake_host.new({ failWidget = { ["lotj-tutorial"] = true }, tables = { ["lotj-settings"] = { deck = false } } })
  host.loadPlugin()
  assert(host.commands["lotj-tutorial"] == nil)
  print("PASS: no tutorial when the widget cannot be created")
end
