-- English strings (I18N-01). The reference locale: every key here must exist
-- in src/domain/locale-pt-BR.lua with the same %{placeholders}
-- (tests/domain/locales_spec.lua). Keys are "area.name"; a plural entry is
-- { one = ..., other = ... } chosen by %{count}.
return {
  -- UI kit (src/adapters/ui/lotj-ui-kit.lua)
  ["kit.close"] = "Close",
  ["kit.dock"] = "DOCK",
  ["kit.off"] = "OFF",

  -- Tutorial (src/adapters/ui/lotj-tutorial.lua). The steps' own text lives in
  -- src/domain/tutorial.lua; pt-BR keys it as tutorial.<step id>.title/body/<n>.
  ["tutorial.window"] = "LOTJ Tutorial",
  ["tutorial.label"] = "GUIDE",
  ["tutorial.command"] = "Open the LOTJ tutorial (lotj-tutorial restart starts over)",
  ["tutorial.head"] = "NEWCOMER GUIDE",
  ["tutorial.step"] = "STEP",
  ["tutorial.hint"] = "The buttons send the command to the game; the answer shows in the main window.",
  ["tutorial.prev"] = "← PREVIOUS",
  ["tutorial.skip"] = "SKIP TUTORIAL",
  ["tutorial.next"] = "NEXT →",
  ["tutorial.start"] = "START →",
  ["tutorial.finish"] = "FINISH AND CLOSE",
  ["tutorial.offline"] = "OFFLINE · nothing sent",

  -- lotj-lang (src/application/language.lua)
  ["lang.show"] = "language: %{choice} → %{lang} (lotj-lang auto | en | pt)",
  ["lang.auto"] = "language: auto → %{lang}",
  ["lang.set"] = "language: %{lang}",
  ["lang.unsaved"] = "language: %{lang} · not saved: it lasts until MudForge closes",
  ["lang.unknown"] = "unknown language: %{word} (lotj-lang auto | en | pt)",
  ["lang.help"] = "Interface language: lotj-lang auto | en | pt",

  -- Window dock (src/adapters/ui/lotj-window-dock.lua)
  ["dock.window"] = "LOTJ Dock",
  ["dock.head"] = "DOCK",
  ["dock.aria"] = "Docked windows",
  ["dock.restore"] = "Restore %{label}",

  -- Launcher (src/adapters/ui/lotj-launcher.lua): one key per window.
  ["launcher.window"] = "LOTJ Launcher",
  ["launcher.head"] = "LOTJ",
  ["launcher.aria"] = "Open a LOTJ window",
  ["launcher.nav"] = "NAV",
  ["launcher.nav.title"] = "Navigation: radar, system and galaxy",
  ["launcher.map"] = "MAP",
  ["launcher.map.title"] = "Holomap (lotj-map native: MudForge's map)",
  ["launcher.room"] = "ROOM",
  ["launcher.room.title"] = "Room panel",
  ["launcher.comms"] = "COMMS",
  ["launcher.comms.title"] = "Comms Hub",
  ["launcher.console"] = "STATION",
  ["launcher.console.title"] = "Station console",
  ["launcher.datapad"] = "PAD",
  ["launcher.datapad.title"] = "Datapad",
  ["launcher.holocron"] = "HOLO",
  ["launcher.holocron.title"] = "Holocron",
  ["launcher.guide"] = "GUIDE",
  ["launcher.guide.title"] = "Newcomer guide",

  -- Status bar (src/adapters/ui/lotj-status-bar.lua)
  ["status.shield"] = "SH",
  ["status.hull"] = "HL",
  ["status.energy"] = "EN",
  ["status.pilot"] = "PILOT",
  ["status.pilot.aria"] = "Pilot seat",
  ["status.speed"] = "Sp: %{value}",
  ["status.hp"] = "HP",
  ["status.mv"] = "MV",
  ["status.force"] = "FORCE",
  ["status.muted"] = "Muted",

  -- Event feed (src/adapters/ui/lotj-event-feed.lua, src/domain/event-feed.lua)
  ["feed.hide"] = "Hide terminal",
  ["feed.show"] = "Show terminal",
  ["feed.miss"] = "MISS",
  ["feed.dodge"] = "DODGE",
  ["feed.launch"] = "Launched",
  ["feed.hyperjump"] = "Hyperjump complete",
  ["feed.hyperReady"] = "Hyperspace calculations complete",
  ["feed.chaff"] = "Chaff released",
  ["feed.chaffClear"] = "Chaff cleared",
  ["feed.leftShip"] = "You left the ship",
  ["feed.connected"] = "Connected",
  ["feed.lost"] = "Connection lost",

  -- Opponent panel (src/adapters/ui/lotj-opponent.lua); actions: src/domain/opponent-panel.lua
  ["opponent.none"] = "No opponent",
  ["opponent.aria"] = "Opponent health",
  ["opponent.kick"] = "Kick",
  ["opponent.bash"] = "Bash",
  ["opponent.disarm"] = "Disarm",
  ["opponent.gouge"] = "Gouge",
  ["opponent.flurry"] = "Flurry",
  ["opponent.flee"] = "Flee",

  -- Ground map (src/adapters/ui/lotj-ground-map.lua)
  ["map.window"] = "LOTJ Ground Map",
}
