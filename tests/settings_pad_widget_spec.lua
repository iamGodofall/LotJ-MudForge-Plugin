-- SETTINGS pad through the fake host (UI-12): the launcher key and lotj-settings
-- open it; a toggle is stored per world and applies at once (Aurebesh reaches
-- every window); RESTORE DEFAULTS; a change from lotj-set redraws the pad.
local fake_host = dofile("tests/support/fake_host.lua")
local P = "lotj-settings"

do
  local host = fake_host.new({ tables = { ["lotj-settings"] = { deck = false, gag_blanklines = true } } })
  host.loadPlugin()
  local widget = assert(host.widgets[P], "the pad exists")
  assert(widget.visible == false, "closed until the player opens it")
  assert(widget.properties.content:find('id="reset"', 1, true))
  host.post("lotj-launcher", "open", { id = "settings" })
  assert(widget.visible == true, "the SET launcher key opens it")
  local view = host.last(P, "view")
  assert(view and #view.general > 0 and view.changed == 2, "it draws the stored switches")
  host.post(P, "toggle", { key = "aurebesh" })
  assert(host.tables["lotj-settings"].aurebesh == false, "stored per world")
  assert(host.last("lotj-datapad", "script").on == false, "applies at once: Aurebesh off reaches the windows")
  assert(host.last(P, "view").changed == 3)
  host.commands["lotj-set"]("auto_radar off")
  assert(host.last(P, "view").changed == 4, "a lotj-set change redraws the pad")
  host.post(P, "reset", {})
  local saved = host.tables["lotj-settings"]
  assert(saved.aurebesh == true and saved.auto_radar == true and saved.deck == true and saved.gag_blanklines == false,
    "RESTORE DEFAULTS stores every default")
  assert(host.last(P, "view").changed == 0 and host.last("lotj-datapad", "script").on == true)
  host.post(P, "ready", {})
  host.post(P, "unknown", {})
  host.post(P, "window", { action = "dock" })
  host.commands["lotj-settings"]()
  assert(widget.visible == true, "lotj-settings undocks and shows it")
  print("PASS: the SETTINGS pad opens, toggles, stores, applies and restores")
end

do -- with the deck on, the pad starts closed and the command opens it
  local host = fake_host.new()
  host.loadPlugin()
  assert(host.widgets[P].visible == false)
  host.commands["lotj-settings"]()
  assert(host.widgets[P].visible == true)
  print("PASS: lotj-settings opens the pad over the deck")
end

do -- widget creation can fail
  local host = fake_host.new({ failWidget = { [P] = true }, tables = { ["lotj-settings"] = { deck = false } } })
  host.loadPlugin()
  assert(host.commands["lotj-settings"] == nil)
  print("PASS: no settings pad when the widget cannot be created")
end

do -- UI-12 colours: the deck's SET key opens the pad; a key colour is stored
  -- per world and repaints the deck at once; DEFAULT puts it back
  local host = fake_host.new()
  host.loadPlugin()
  host.post("lotj-deck", "dock", { id = "settings" })
  assert(host.widgets[P].visible == true, "the deck's SET key opens the pad")
  host.post(P, "tab", { id = "keys" })
  assert(host.last(P, "view").tab == "keys")
  host.post(P, "color", { group = "keys", id = "red", value = "#ff8800" })
  assert(host.tables["lotj-colors"].keys.red == "#FF8800", "stored per world")
  local theme = host.last("lotj-deck", "deckTheme")
  assert(theme.vars["key-red-2"] == "#FF8800", "the deck repaints with the new key colour")
  host.post(P, "colorDefault", { group = "keys", id = "red" })
  assert(host.last("lotj-deck", "deckTheme").vars["key-red-2"] == "#EB2E24", "DEFAULT: the deck's own red again")
  host.post(P, "tab", { id = "text" })
  host.post(P, "color", { group = "text", id = "paper", value = "#ffffff" })
  assert(host.last("lotj-deck", "deckTheme").vars.paper == "#FFFFFF", "text colours repaint the deck too")
  host.post("lotj-deck", "dock", { id = "settings" })
  assert(host.widgets[P].visible == false, "a second press closes it")
  print("PASS: key and text colours are stored and repaint the deck live")
end

do -- stored colours apply from the start
  local host = fake_host.new({ tables = { ["lotj-colors"] = { keys = { blue = "#C080FF" } } } })
  host.loadPlugin()
  host.post("lotj-deck", "ready", {})
  assert(host.last("lotj-deck", "deckTheme").vars["key-blue-2"] == "#C080FF")
  print("PASS: saved colours apply on load")
end
