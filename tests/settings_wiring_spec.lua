-- FND-04 and FND-06 through the fake host: GMCP negotiation, lotj-set and Aurebesh.
local fake_host = dofile("tests/support/fake_host.lua")

do -- loaded while connected: one Core.Supports.Set; reconnect asks again
  local host = fake_host.new()
  host.loadPlugin()
  assert(#host.gmcpSent == 1 and host.gmcpSent[1][1] == "Core.Supports.Set" and host.gmcpSent[1][2] == '["Ship 1", "Galaxy 1"]')
  host.env.onConnect(host.session.id)
  assert(#host.gmcpSent == 1, "onConnect for the same connection does not repeat it")
  host.session.connected = false
  host.env.onDisconnect(host.session.id)
  host.session.connected = true
  host.env.onConnect(host.session.id)
  assert(#host.gmcpSent == 2, "a new connection asks again")
  print("PASS: Core.Supports.Set once per connection")
end

do -- offline at load: nothing until onConnect
  local host = fake_host.new({ connected = false })
  host.loadPlugin()
  assert(#host.gmcpSent == 0)
  host.session.connected = true
  host.env.onConnect(host.session.id)
  assert(#host.gmcpSent == 1)
  print("PASS: offline load waits for the connection")
end

do -- lotj-set persists per world; Aurebesh off reaches the kit windows
  local host = fake_host.new({ tables = { ["lotj-settings"] = { aurebesh = false } } })
  host.loadPlugin()
  local console = host.widgets["lotj-station-console"].properties.content
  assert(console:find("<body>", 1, true), "Aurebesh off: the page starts in Basic")
  host.commands["lotj-set"]("aurebesh on")
  assert(host.tables["lotj-settings"].aurebesh == true)
  local last = host.messages["lotj-station-console"][#host.messages["lotj-station-console"]]
  assert(last.event == "script" and last.on == true)
  last = host.messages["lotj-datapad"][#host.messages["lotj-datapad"]]
  assert(last.event == "script" and last.on == true)
  assert(host.last("lotj-room-panel", "script").on == true, "the room panel follows Aurebesh too")
  host.commands["lotj-set"]()
  local printed = 0
  for _, call in ipairs(host.calls) do
    if call[1] == "print" and tostring(call[2]):find("^LOTJ ") then printed = printed + 1 end
  end
  assert(printed == 1 + #dofile("src/domain/settings.lua").list, "one line for the change, then one per setting")
  local fresh = fake_host.new({ tables = host.tables })
  fresh.loadPlugin()
  assert(fresh.widgets["lotj-datapad"].properties.content:find("<body class=\"script\">", 1, true), "the next session keeps it")
  print("PASS: lotj-set persists and switches Aurebesh live")
end

do -- no datapad or console: changing Aurebesh still works
  local host = fake_host.new({ failWidget = { ["lotj-datapad"] = true, ["lotj-station-console"] = true, ["lotj-room-panel"] = true } })
  host.loadPlugin()
  host.commands["lotj-set"]("aurebesh off")
  assert(host.tables["lotj-settings"].aurebesh == false)
  print("PASS: settings work without the kit windows")
end
