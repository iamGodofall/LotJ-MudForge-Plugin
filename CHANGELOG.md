# Changelog

All notable changes to LOTJ Companion. Versions follow [Semantic Versioning](https://semver.org/).
The plugin table version in `src/lotj.lua` and the newest release here must match:
`python3 scripts/release.py check X.Y.Z`.

## [Unreleased]

### Added
- **Fixed deck (base UI):** the player's whole screen follows the themed console from the Figma section "05 · Consoles por tema" (neutral). It is one locked widget over the window, laid out declaratively and re-fitted on `windowResize`:
  - the room CRT;
  - the station strip (NAV, COMMS, DATAPAD, SYSTEMS; FULL opens each one's floating window) above the game terminal;
  - flight instruments and the target lock, only while aboard a ship;
  - channel keys with the chat log, context quick keys (ship or ground) with the command slot (history on ↑/↓), and status lights with the vitals line.

  MudForge's own terminal, chat, party, status and map widgets are hidden while it is on. Room text printed before `Room.Info` arrived is removed from the terminal. `lotj-layout unlock | lock | reset` frees or relocks it; `lotj-set deck off` returns to MudForge's widgets.
- **Holomap:** our own map window, a blue isometric hologram. It shows the rooms of your current area and floor from MudForge's map, with exits as lines, your room pulsing and a fading dotted trail of your last 3 steps. It also has floor keys, the room name on hover, the amenity symbols (Hotel H, Bank B, ...) and a translucent **LEGEND** button that shows the legend on hover. Click a room to walk there (`map_click_walk`). The **MAPA** key and `lotj-map` open it; `lotj-map native` opens MudForge's own map. It is a floating window that never docks: drag it by its head, resize it from its edges.
- **Starter map:** on the map's first load, the rooms of the upstream LotJ Mudlet UI `starter-map.dat` (Ring of Kafrene, 173 rooms) are merged into MudForge's map when they are missing, as the upstream mapper does for an empty map. `scripts/map/build_starter_map.py` generates `src/domain/starter-map.lua` from MudForge's export of that file.

### Changed
- **Console look everywhere:** the Navigation, the Comms Hub and the status bar now wear the same console as the kit windows. Text is green phosphor on a dark CRT with scanlines, headers are hull-coloured strips with lit square keys, the type is mono, and the native title bar is painted as the hull (`src/adapters/ui/lotj-console-skin.lua`).
- **Room panel exits:** each exit key shows only the destination room. LotJ's `Room | Area` name is cut at the `|`, and the full name shows on hover.

## [1.0.3] - 2026-11-30

Fixes from the first session on the real game (MudForge 2.0.6762, Windows).

### Fixed
- **Room panel and new rooms:** walking to a new room while the old room's exits listing was still open left the panel without a description. The new room's description also stayed in the terminal. Every line is now kept until `Room.Info` for the new room arrives.
- **`Cannot read properties of null (reading 'index')`:** MudForge's Lua can keep a hole when `nil` is appended to a list, and the hole reaches the page as `null`. The flight gates and live readouts no longer append `nil`, and every page drops `null` entries from lists.
- **Clipped windows:** our windows add 30 px for the native title bar, so the launcher keys, the room panel's exits and the tutorial buttons are no longer cut off.
- **Event feed:** it no longer shows a frame or a permanent "Hide terminal" button over the terminal. The toggle appears only while the pointer is over the feed.
- **`lotj-theme` frames:** the console frame now also reaches the Status, Map and Party widgets, whose ids (`status`, `map`, `group`) were confirmed in the client.

### Added
- `docs/mudforge-feedback.md`: MudForge limitations we hit, each with its impact, our workaround and the request, to send to the MudForge owner.
- `docs/lotj-feedback.md`: GMCP suggestions for the LotJ staff, including what LotJ would send for MudForge's graphical RPG map. It is based on the `Room.Info` captured from the real game.

## [1.0.2] - 2026-11-30

Second batch of fixes from the Mac client test.

### Fixed
- Lua lists reach the widget page as numbered objects (`{"1":..}`), or as `{}` when empty. The client also ignores a page's attempt to replace `mudforge.onMessage`. Every page now reads its messages through `LotjOnMessage`, which turns those objects back into lists. This fixes the ship gauges (`hud.gauges.forEach`), the room description and exits, and the other lists.
- Dragging our windows no longer lags. They move with MudForge's native title bar, painted as the hull, instead of a drag that went through Lua on every mouse move.
- The room panel reads LotJ's real `Obvious exits:` block. `East  - Enter The Game World` becomes an exit button with its destination; the lines after it are the entities.
- The event feed is a frameless overlay near the top, no longer a titled window over the command line.

### Added
- Console mode: `lotj-theme` gives MudForge's own widgets (terminal, chat and the others the client reports) the console frame: hull title strip, bezel border and a dark CRT body. `lotj-theme widget <id>` frames one more widget, and `lotj-theme off` puts everything back.
- `lotj-debug room` prints the last `Room.Info` and what the room panel read, for bug reports.
- `docs/client-checklist.md` is now a step-by-step guide for testers: what to type, what should happen, and what to send.

## [1.0.1] - 2026-11-30

First fixes from the MudForge client test on the Mac.

### Fixed
- Widget pages broke when Lua sent an empty table, which arrives as `{}`, not `[]`. The tutorial's last step and the room panel with no room raised `forEach is not a function`. Every page now turns an empty object into an empty list before using it.
- The tutorial's last step shows **CONCLUIR E FECHAR**, which finishes the tutorial and closes it.
- Console keys keep the same size when the label switches from Aurebesh to the translation on hover. The translation is now drawn bold, so its weight matches the Aurebesh.

### Changed
- Nothing opens by itself on load. A new **launcher strip** has one key per interface: NAV, MAPA, SALA, COMMS, POSTO, PAD, HOLO and GUIA. The `lotj-*` commands still work.
- The client theme is now the LotJ console instead of a blue palette: warm-grey hull on the Forge chassis, green-phosphor screens, amber accents and a phosphor terminal. `lotj-theme` reapplies it, together with the Fixedsys terminal font; `lotj-theme off` goes back to Forge.

## [1.0.0] - 2026-11-29

First public release. Offline specs cover every feature on Lua 5.1 and 5.4;
the MudForge client checks still to do are listed in `docs/compatibility.md`.

### Piloting and space
- Ship HUD row with shield, hull and energy values, `Sp:` speed and the pilot light (SHIP-01).
- Radar and Proximity readouts, including "You fail to work the controls properly." (NAV-03).
- Automatic radar after launch and hyperjump, a HYPER key, the chaff badge and automatic tab switching (NAV-04..07).
- Flight panel with launch, land, course, calculate and hyper; its keys follow the ship state (NAV-10).
- Galaxy map built from `Galaxy.Systems`, with right-click `calculate` and `showplanet` menus (GAL-02, GAL-03).
- Local galaxy markers with `gmap add|list|remove|clear`, saved per world (GAL-01).

### HUD and combat
- Vitals and opponent rules: partial packets, Force shown only when there is a Force pool, opponent hidden out of combat (HUD-01).
- Spam-free event feed with damage flash, numbers and toasts (HUD-02).
- Combat statistics from combat lines (HUD-03).
- Opponent panel with quick actions (HUD-04).

### Room and ground
- Game lines classified in the domain (FND-05).
- Fixed room panel with the description and exit buttons (ROOM-01).
- Room entity list with a right-click menu of sourced commands (ROOM-02).
- Ground mapper parity with the upstream automapper (ROOM-03).
- Ship, follow, taxi, dark room and invalid-move states (ROOM-04).

### Comms, onboarding and tools
- Comlink channel and code per character (COMMS-02).
- Clickable datanet, changes, mail and note lines (ONB-04).
- Datapad first delivery (DATA-01).
- Holocron help topics by category, with official help links (ONB-03).
- Guided tutorial you can skip and resume (ONB-01).
- Daily session log, one file per day, which can be turned off (UTIL-08).

### Foundation and release
- Onion layout under `src/{domain,application,adapters/{ui,gmcp,text,host}}`, with `src/lotj.lua` as the only composition root (FND-02).
- Application event bus: after loading, only `plugin` and the MudForge hooks are global (FND-03).
- Release regressions and the compatibility matrix in `docs/compatibility.md` (QA-04).
- A `vX.Y.Z` tag publishes a reproducible plugin ZIP with its SHA-256; install, update and recovery are in `docs/INSTALL.md` (REL-01).

### Not included
- NAV-09 (knowing an enemy has locked on to us): no game source; blocked.
- Automation: UTIL-01..06 and NAV-11, held back by the LotJ anti-bot rule.

## [0.2.0]

### Added
- Navigation cockpit with the isometric radar, public galaxy chart, ground mapper, live vitals, Comms Hub, station consoles, Datapad and settings.
