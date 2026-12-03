# UI command catalog (FIG-01)

Every LotJ help topic has exactly one UI destination in [command-ui.json](command-ui.json).
The design lives in the local HTML, built from the plugin's own code:

- **Deck** (ground, helm, every faction console): `python scripts/dev/build_preview.py --serve`, then `deck.html#<scene>:<console>` (e.g. `#helm:sith`).
- **Console cards and phone screens** (FIG-04..07): `python scripts/ui/cards/build_gallery.py` writes `scratch/preview/cards.html`, one anchored card each (`cards.html#fig04_combate`).

Screens are approved there before any plugin code is written.

| File | Role |
|---|---|
| `command-ui.json` | Generated. Kind, area, pattern, typed arguments per syntax variant, status, design screen (`design_node`). |
| `overrides.json` | Hand decisions by topic (`status`, `pattern`, `area`, `kind`, `note`). |
| `design-nodes.json` | The design's screens (named by a slug of their title) and the help topics each one draws. A topic claimed by a screen becomes `designed`. |

Regenerate after changing any input:

```
python scripts/ui/build_catalog.py
python tests/test_command_ui_catalog.py -v
```

CI fails if a topic has no destination, the committed catalog is stale, or a design link points at a screen that is not in `design-nodes.json`.

## Values

- **kind**: `command` (has syntax), `passive` (automatic skill), `reference` (no syntax line).
- **pattern**: `direct`, `target`, `form`, `flow`, `toggle`, `list`, `editor`, `craft`, `comms`, `readout`, `reference`, `palette`. Definitions are in the `patterns` table of the catalog.
- **status**: `planned` → `designed` once drawn; `gap` (no data source or API), `inactive` (help says it is no longer used), `restricted` (needs a role).

## Known limits

- Patterns are inferred from the syntax line. Each FIG phase reviews its area by hand and records corrections in `overrides.json`.
- 446 topics have no `Syntax:` line. Some of them are still commands described in prose (for example `NAVCOMMANDS`). The phase that owns the area moves them out of `reference` with an override.
- Responses to commands are not known without a live session; flows show them as pending until they are confirmed in game.

## Visual direction

- Old Star Wars computer terminal: amber phosphor on near-black by default, square corners, Share Tech Mono / Rajdhani / Bruno Ace SC, glow on active frames, tick rulers and segment bars
- Hardware language: every panel lives in a physical console — gunmetal hull with seams and vents, light-grey screen bezels with an LED pill and status dot, red vector screen art, white square keys, LED dashes and knobs on the deck (reference photo supplied by the user; the EMPIRE console, `deck.html#ground:empire`).
- Dense: spacing 2–16 px, text 10–13 px.
- Long text is an in-world object: the datapad is a floating window that minimizes to the window dock.
- Universal fallback: the command bar with fuzzy autocomplete. It is our own widget, because MudForge does not expose what is typed in its native command line; a choice can be handed to it with `focusPrompt(text)`.
- Themes: default amber, or the clan theme derived from the clan name colour (GMCP `CLAN`, colours set in game with `clancolorname`). Presets: amber, blue sensor, imperial red, green console.
- Ground map (FIG-03): holographic isometric map in the style of Star Wars Jedi: Fallen Order, built from MudForge mapper coordinates.

## Console key and depth

- Keys are the Console Key (`.dk` in the deck, `key` in the UI kit): a fully coloured square cap that looks lit, sunk in a dark well. Depth comes from the well's inner shadow and bottom lip, the cap's top-light gradient, top highlight and bottom shade, a gloss band, a coloured glow and a drop shadow. Nothing is flat.
- Colours: Amber, Green, Red, Blue, White. States: Rest (lit), Hover (brighter, label in Basic), Pressed (cap sinks, glow shrinks), Off (unlit, command unavailable).
- The label sits above the key in Aurebesh (font "Aurebesh AF" Canon) and turns into Basic (Share Tech Mono) on hover. A player setting turns Aurebesh off (`Script labels` false, `Basic labels` true).
- Shared CSS carries this everywhere: the key caps (`.dk.<colour>` with `--k1..3` and `--k-glow`), `.casing` (console bodies, cards), `.inset`/`.screen` (screens, lists, input wells) and the theme tokens (`src/domain/deck-themes.lua`); the cards use the same caps in `scripts/ui/cards/svgkit.py`. Changing one updates every page that uses it.
- The holographic map stays flat and translucent on purpose: it is a projection, not hardware.
- The datapad casing uses the same language: bevelled hull with a drop shadow, recessed screen bezel, glass glare over the screen, glowing status lights and Console Key hardware keys.

## Every control has a purpose

No loose decoration that looks like a control. Each key sends one real command (radar, proximity, chaff, launch, land, autopilot), each light shows a named state read from GMCP or confirmed text (shields up, hyper ready, target sent, unread channel), each toggle is a real on/off command (autopilot, headlights, cloak), and each display says its data source and age. Hull structure (vents, seams, rivets) is the only non-functional art.

## Console per theme

Each theme is a whole console, not a recolour: hull, bezels, screen art, keys and screen colour all change, while the screen layout and the components on them stay the same.

| Theme | Console | Used when |
|---|---|---|
| Neutral (default) | Freighter: warm grey ribbed hull with rivets, rounded CRT bezels with scanlines, amber screens, round coloured buttons and toggles | Default for everyone, and for any clan without its own console |
| Every other faction | One console each, listed with its lore in [faction-themes.md](faction-themes.md) | Any player may pick one; the clan's console is suggested |

The clan comes from GMCP (`CLAN`); its colour from the clan name colour set with `clancolorname`.

## RP log is one timeline

Say, emote and comms share one chronological log. They differ only by layout signals, never by recolouring the game's ANSI text: say has a speaker-name column, emotes are indented narration, comms (tell, clan, ship) get a faint band, a channel-coloured left bar and a short tag, and OOC/system lines are small and dim. Chips filter each kind; CommNet 0 keeps its own tab.

## Screen layout (desktop 1440)

Status strip on top; left 340 px = room panel on the ground or the current station at the helm; centre = RP log (flexible, never covered by fixed panels); right 380 px = holographic map on the ground or radar + target cockpit at the helm; bottom = command bar with autocomplete and the window dock. Taking the helm (GMCP) swaps the left and right panels; the RP log stays put. Everything else opens as a floating window that docks. Side panels collapse; below 1280 px the right panel becomes a tab.

## Required elements (check every screen that shows the piece)

Shared pieces are one component in code (kit, deck CSS); screens reuse it, never a redrawn copy.

- **Radar 3D** (component "Radar 3D · painel"): source + age + range; three range rings; our ship with the commanded-course arrow (SHIPHEAD); every contact with a Δz stem from our plane; trail dots; dashed estimated heading only after two readings, "hdg ?" otherwise; planets in green; selected target ringed in red; view filters (ships, planets, missiles); contact list with distance and Δz sharing the selection; RADAR, PROX, CHAFF keys and range; translucent LEGEND button whose tooltip (on hover) holds the legend.
- **Target cockpit**: state (none, selected, sent, lost); name, distance, Δz, heading; TARGET (confirm once per ship), FACE, FIRE ▾ (only when sent) with weapon list; lost = actions grey + RADAR.
- **Room panel**: name, area/planet, description, people/ships/objects with ☰ menus, exit list: direction, destination name from the mapper, door state, PEEK (scan <dir>) with the result and its age; no compass (the numpad already moves), actions, source + age.
- **RP log**: one timeline; say name column; indented emotes; comms band + channel bar + tag; own-line marker; dim OOC/system; filter chips with unread; game ANSI colours untouched.
- **Holo map**: area name, explored %, deck selector, you, a dotted trail of your last 3 steps fading from your room to nothing, explored/seen rooms, open/locked exits, turbolift, faded other deck, translucent LEGEND button with the legend as a hover tooltip, places list, controls.
- **Datapad**: a physical device window (casing, screen, lit hardware keys, BIO LOCK and RX lights) with FILES (slots; view, edit with to/from/subject, send, show, copy, download, eject, delete), INBOX (receive), DISKS (load), SECURITY (setbiometrics) and STATUS (datastat); docks with [_].
- **Legends** are never a fixed panel: always a translucent LEGEND button with the legend in a hover tooltip.

## FIG-04 · character and combat

Section "FIG-04 · Sheet, gear, combat, Force and medical" of `cards.html`. Every command of the stations `sheet`, `gear`, `combat`, `force` and `medical` has a key; the label and hint come from the help's own syntax lines (`scripts/ui` catalog), so nothing is invented.

- Vitals bars read GMCP `Char.Vitals` (hp, move, mana = Force); the enemy strip reads `Char.Enemy`.
- Red keys are aggressive acts on a target and ask once, like TARGET on ships; white keys open the target picker; ▸ opens a form.
- Equipment and injury rows come from the game's own output (`equipment`, `injurys`).
- Gap: death, hospital and clone flows are not drawn because the local help index has no prose for DEATH and CLONES.
- Cards from FIG-04 on are generated as SVG with the depth (gradient caps, glow and shadows) built in.

## FIG-05 · professions, economy and datapad

Section "FIG-05 · Trade, workshop, slicer, droids and datapad" of `cards.html`. Stations `trade`, `workshop`, `slicer`, `droids` and `datapad`, one key per command (help syntax). Credits and droid rows are examples of the game's own `money`/`bank` and `droidstat` output; the full datapad device stays in the FIG-03 section and these keys open it. LEADPLANET, SHOWPLANET and SHOWRACE move to FIG-06.

## FIG-06 · clans, planets, events, onboarding and system

Section "FIG-06 · Clan, planets, events, welcome and system" of `cards.html`. Stations `clan`, `planet`, `events`, `onboarding` and `system` (the catch-all, so every command has a panel). "Extras" lists help topics routed to the FIG-02 stations and to COMBATE after those screens were drawn. The catalog test now requires a station for every non-reference topic. Race and class pages stay reference topics in the Holocron; character creation runs in the game's own prompts.

Section "FIG-04..06 · Mobile 390 (replaced)" of `cards.html` shows the phone layout for the new stations (Combat with vitals bars from `Char.Vitals`, Workshop, Clan). Each phone shows one station: its first 12 keys with ▾ MORE for the rest, the game log below, the command line, and five station tabs. Generated by `scripts/ui/cards/mobile.py`.

## UI-02 · how the design becomes widgets

Every console panel is an HTML widget, not a Lua canvas: inputs, hover labels and CSS depth work there, and the page script runs under the widget JS coverage gate. Radar and holo map stay `<canvas>` elements inside their HTML widgets.

- **One frameless widget per panel.** `src/adapters/ui/lotj-ui-kit.lua` creates each window with `transparent = true` and `appearance = { showTitleBar = false, autoHideSettingsCog = true }`, so MudForge draws no frame and the casing is ours. Players can still tile a window; every page reflows to its tile.
- **Shared kit.** Theme tokens (neutral console from the datapad design, Empire clan console), casing, bezel, CRT with scanlines, soft keys, the Console Key (well, lit cap, glow; Aurebesh label that turns to Basic on hover; `{ event = "script", on = false }` turns Aurebesh off) and `{ event = "theme" }` to swap tokens at runtime.
- **Font.** Aurebesh AF Canon (AurekFonts, CC-0) is embedded as a data URI by `scripts/ui/embed_font.py`; see `assets/fonts/README.md` for fonts that must not ship.
- **Moving and docking.** Without a title bar MudForge cannot drag the window, so the casing head is a grip: the page sums pointer deltas per frame and Lua calls `moveWidget`. [_] (DOCK) hides the window with a plain `hideWidget` and adds a lit key to `lotj-window-dock`; the key restores it. OFF hides it; `lotj-datapad` reopens it. Docked tiles ignore `moveWidget`, as MudForge documents.
- **Datapad (DATA-01).** FILES, INBOX, DISKS, SECURITY and STATUS; each key sends one `datamem`/`datastat` syntax line from the help (`src/domain/datapad.lua`); DELETE and EJECT ask once. Game replies stay in the main window because their format is unknown without a live session. Gaps: slot contents, the BIO LOCK/RX lights and the memory gauge from the datapad design need confirmed `datamem`/`datastat` output; the file body is typed in the game's own editor.

## UI-03 · station consoles, palette and Holocron

The console cards (FIG-02..06) are one widget, `lotj-station-console`, fed by `src/domain/console-catalog.lua`. That module is generated from `command-ui.json` by `python scripts/ui/build_consoles.py` (CI runs `--check`), with the same label, hint and colour rules as the card generator (`scripts/ui/cards/svgkit.py`), so a catalog change updates the cards in `cards.html` and the plugin together.

- **Stations:** group tabs (SHIP, ROOM, CHARACTER, TRADES, WORLD, SYSTEM) and one tab per station. `lotj-console <station>` opens one directly (e.g. `lotj-console pilot`).
- **Keys:** one per help command. A key without arguments sends at once; a key marked ▸ opens a form with one field per placeholder, a variant picker when the help lists several forms, value chips for literal choices, and the help's notes. Labels with the same name on a card share one key that keeps every variant.
- **Sending:** the help syntax becomes a template (`course {1} {2} {3}`). Empty required fields, non-whole numbers and numbers outside the help's range send nothing; `;` and control characters cannot stack commands. Red (aggressive) keys need a second press of the same command. Inactive commands are dark and send nothing.
- **Palette:** the search field finds keys first (label, syntax, topic), then Holocron topics. A key hit opens its station and form; it is never pressed for you. A Holocron hit sends `help <topic>`.
- **Passive skills** (readout topics) are listed as text under the keys: there is nothing to send.
- **Datapad station:** ABRIR DATAPAD opens the UI-02 device.

Gaps: the live panels with a GMCP source are wired in UI-04 below; injuries, credits and droid rows still need a confirmed text source. Command replies stay in the main window. Not yet checked inside MudForge (DEV scenario `station_console`).

## UI-04 · live readouts on the station consoles

The station console draws a strip of gauges above the keys of the open station. Only GMCP packages the game is known to send feed it (the same fields the upstream `lotj-mudlet-ui` reads); the rules live in `src/domain/live-readout.lua` and the use case in `src/application/live-readout.lua`. Hovering a gauge names its source.

| Station | Readouts | Source |
|---|---|---|
| PILOT (`pilot`) | SEAT, SPEED, HULL, SHIELD, ENERGY | `Ship.Info` piloting, speed/maxSpeed, hull/maxHull, shield/maxShield, energy/maxEnergy |
| NAVIGATION (`nav`) | SEAT, POSITION, SPEED | `Ship.Info` piloting, posX/posY/posZ, speed |
| WEAPONS (`weapons`), ENGINEERING (`engineering`) | HULL, SHIELD, ENERGY (+ SPEED on engineering) | `Ship.Info` |
| FLEET (`fleet`) | SEAT, HULL, SHIELD | `Ship.Info` |
| ACCESS, RADIO, SHIPYARD (`access`, `comms`, `shipyard`) | SEAT | `Ship.Info` piloting |
| COMBAT (`combat`) | HEALTH (with the wimpy mark), MOVEMENT, FORCE, ENEMY · name | `Char.Vitals` hp/maxHp, wimpy, move/maxMove, mana/maxMana; `Char.Enemy` name, percent |
| SHEET (`sheet`) | CHARACTER, HEALTH, MOVEMENT, FORCE | `Char.Info` name; `Char.Vitals` |
| FORCE (`force`) | FORCE, HEALTH | `Char.Vitals` |
| MEDICAL (`medical`) | HEALTH, MOVEMENT | `Char.Vitals` |

- A packet that leaves fields out keeps their last value, like the status bar. Numbers sent as strings are read; anything else hides that gauge.
- POSTO reads `Ship.Info.piloting`, which is true in the pilot seat (upstream lights its pilot icon on it): PILOTANDO, otherwise A BORDO. GMCP sends no ship name.
- FORCE appears only when `maxMana > 0` (Force-sensitive characters), as in the upstream info panel.
- The enemy name loses its `&x` colour codes; a `Char.Enemy` without a name (fight over) removes the gauge. An empty `Ship.Info` (left the ship) removes the ship readouts.
- Disconnecting clears every readout: nothing the game said before is shown as current.
- Each GMCP package keeps one listener in `src/lotj.lua`, which feeds its old widget (status bar, cockpit) first and then the live readouts.

Gaps (no confirmed source, so nothing is drawn): injuries (`injurys`), credits (`money`/`bank`), droid rows (`droidstat`), datapad slots and every other station. Their game output is plain text whose format has not been captured from a live session; each needs a recorded sample and a parser with fixtures before a panel shows it. DEV scenario: `lotjdev live_readout`. Not yet checked inside MudForge.

## FIG-07 · phones sized for the iPhone SE (375×667)

Section "FIG-07 · iPhone SE 375×667" of `cards.html`. It replaces the "Mobile 390" phones, which stay in the gallery marked as replaced. Generated by `scripts/ui/cards/mobile_se.py`; `tests/test_mobile_se.py` checks the rules below on every screen.

- Base size is the smallest supported phone: 375×667 pt with a 20 pt status bar. Larger phones get more log lines, not a different layout.
- Text is 11 pt or larger; the game log is 13 pt (18 pt lines). Every key, tab and suggestion chip is 44 pt tall.
- Phone keys show the Basic label. There is no hover on touch, so Aurebesh labels stay a desktop setting; long-press a key shows its help syntax.
- Two states. **Keys** (keyboard closed): header, vitals strip, game log, 8 keys + MORE ▾, command line, 5 station tabs. **Typing** (iOS keyboard open, 216 pt keys + 44 pt QuickType bar = 260 pt): keys and tabs fold away; the vitals strip, about 11–13 log lines, the fuzzy matches (44 pt chips) and the command line stay above the keyboard.
- Screens: Radar, Target sheet, CALCULATE flow with the numeric pad, Room, RP typing, Map, Combat typing, and one Keys screen for every other station: Pilot, Weapons, Comms, Access, Engineering, Fleet, Shipyard, Sheet, Combat, Force, Gear, Medical, Trade, Workshop, Slicer, Droids, Datapad, Clan, Planets, Events, Help and account, System. The test fails if a catalog station has no phone screen.
- Keys follow a hand-picked "most used" order per station, then catalog order. Stations with 8 or fewer commands show them all with no MORE ▾ key, and the log takes the rows they do not need.
- Navigation: the 5 tabs follow the context (ship, ground, character, work, clan). The MORE tab opens "Stations", every station grouped as 44 pt keys. The MORE ▾ key opens the station's full A–Z list with syntax, a fuzzy filter and a letter rail. Contact rows and HERE rows are 44 pt list rows instead of the desktop table; empty compass cells are dashed wells, not keys.
- Earlier "Mobile 390" phones failed on the SE: they were 780–844 pt tall (the tabs fell off a 647 pt screen), most text was 8–9 pt, keys were 32 pt, and with the keyboard open the log disappeared.

## NAV-10 · flight keys follow the ship state

The flight keys of the PILOT and NAVIGATION consoles (`src/domain/flight-gates.lua`) stay on the console but go dark, with the reason on hover and in the readout, when `Ship.Info` rules them out. A packet that leaves `piloting` or `posX` out keeps the last value; an empty packet, a new connection or a disconnect clears the state. Stale values can only leave a key usable, never block one, so no key needs "not in space":

| Key | Needs | Reason shown |
|---|---|---|
| LAUNCH, AUTOPILOT | pilot seat (`piloting = true`) | ONLY IN THE PILOT'S SEAT |
| LAND, COURSE, SPEED, FACE, MATCHVECTOR, CALCULATE | pilot seat, `posX` present (in space) | ONLY WHILE FLYING IN SPACE |
| RADAR, PROXIMITY | any non-empty `Ship.Info` (aboard) | ONLY ABOARD A SHIP |

- Before the first `Ship.Info` and after a disconnect the state is unknown and nothing is blocked, so a missing packet never hides a command.
- The keys are redrawn only when aboard, pilot seat or space changes, not on every space tick.
- HYPER is the navigation cockpit's key (NAV-05): it lights only after the game reports the hyperspace calculation.
- All commands are the help's own syntax lines (LAUNCH, LAND, COURSE, CALCULATE/HYPERSPACE). Not yet checked in a live flight.
