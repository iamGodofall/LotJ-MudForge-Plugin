-- NAV-04..07 through the fake host: game lines reach the cockpit and the radar.
local fake_host = dofile("tests/support/fake_host.lua")

local LAUNCH = "The ship leaves the platform far behind as it flies into space."
local READY = "[Status]: Hyperspace calculations have been completed."
local COCKPIT = "lotj-scrapper-cockpit"

local function boot(options)
  local host = fake_host.new(options)
  host.loadPlugin()
  host.post(COCKPIT, "ready", {})
  return host
end

do
  local host = boot()
  assert(host.last(COCKPIT, "flight").hyperReady == false, "ready publishes the flight state")
  host.line(LAUNCH)
  assert(host.sends[#host.sends] == "radar", "launch requests one radar readout")
  local sends = #host.sends
  assert(host.last(COCKPIT, "tab").name == "system")
  host.line(READY)
  assert(host.last(COCKPIT, "flight").hyperReady == true)
  host.post(COCKPIT, "hyper", {})
  assert(host.sends[#host.sends] == "hyper" and #host.sends == sends + 1)
  host.line("A burst of chaff is released from the ship.")
  assert(host.last(COCKPIT, "flight").chaff == true)
  local chaffTimer = host.timers[#host.timers]
  assert(chaffTimer.interval == 20000)
  chaffTimer.callback()
  assert(host.last(COCKPIT, "flight").chaff == false)
  host.line("You exit the ship.")
  assert(host.last(COCKPIT, "tab").name == "map")
  host.session.connected = false
  host.env.onDisconnect(host.session.id)
  host.post(COCKPIT, "hyper", {})
  assert(host.last(COCKPIT).event == "disconnected", "HYPER while dark reports it")
  print("PASS: flight lines drive radar, HYPER, chaff and tabs")
end

do
  local host = boot({ tables = { ["lotj-settings"] = { auto_radar = false, auto_tabs = false } } })
  host.line(LAUNCH)
  assert(#host.sends == 0 and host.last(COCKPIT, "tab") == nil, "auto radar and tabs can be turned off")
  host.line("Jaina says 'Hyperjump complete.'")
  assert(#host.sends == 0)
  print("PASS: auto radar and auto tabs follow lotj-set")
end
