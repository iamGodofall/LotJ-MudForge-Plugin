# Changelog

All notable changes to LOTJ Companion. Versions follow [Semantic Versioning](https://semver.org/).
The plugin table version in `src/lotj.lua` and the newest release here must match:
`python3 scripts/release.py check X.Y.Z`.

## [Unreleased]

### Added

- **COURSE to a radar contact:** a contact's menu has COURSE, which flies to where the radar saw it (`course X Y Z`; LotJ steers only to coordinates). The points on the 3D radar open the same menu as the CONTACTS rows, with a right click (not a drag) or a long press.
- **Every command on a contact:** the CONTACTS and radar menu also has JUMP ▸ (an in-system `calculate local X Y Z` 600 units short of the contact, as the navcomputer refuses within 500), LAND ▸ (`land <name> `), and the canopy's MATCHVECTOR, DOCK, BOARD, TRACTORBEAM and JAM. Steering commands need the controls in space.

### Fixed

- At the controls on the pad, the canopy showed stars: LotJ sends the ship's coordinates while it is docked. After boarding or landing the ship counts as docked until the launch or hyperjump line, or a speed above 0.
- **Stutter in flight (PERF-01):** the deck no longer rebuilds every key on each game update (about every 2 s in flight, ~100 ms each time): a panel whose data did not change keeps its keys, so none repaints its wear or is measured again; a contact that only moved keeps its row (its menu and click too), and the 3D radar is built again only when what it shows changed.
- **Stutter in flight (PERF-02):** each ship update builds the deck view once, not three times, and the plugin sends half the messages to the screen; a label without placeholders skips the translation formatter, and repeated translations are reused until the language changes (about 4x less work per update).
- A skill key shows only where the skill is used (BEG showed at the helm): character skills off a ship (combat also aboard in a fight), Slicer and Medical anywhere, flight skills in space at the controls, hover FLY at the controls off space.

## [1.1.0] - 2026-12-08

### Added

- **Flight test fixes (2026-12-08):** the RP LOG stays at its last line when the canopy opens over it; a room description the game wraps reads as one entry; the radar's system line no longer shows alone in the RP LOG; radar contacts on one bearing stack their names instead of writing over each other; the CHAFF key burns while the chaff is out.
- **A painted canopy (ART-01):** every theme's cockpit window is painted art (Recraft, its glass cut out) instead of the drawn frame: the neutral freighter, the Republic's white senate cruiser, the Hutts' gilded palace barge, the Mandalorian T-visor and the other fifteen; the stars, speed streaks, reticle and contacts show through it. `scripts/art/recraft.py` makes the art and keeps each prompt and cost.
- **Quick Actions tip on phones (UI-19):** picking a deck theme on a phone says once, per world, where to hide MudForge's own Look / Inv / Who / Score row (Settings → Automation → Quick Actions → Show quick actions on phones). The deck turns to the RP LOG so the TIP popup is seen. A plugin cannot hide the row itself (MudForge feedback 2.7).
- **Local CI (QA-10):** GitHub Actions is over budget while the repo is private, so a pre-push hook (`.githooks/pre-push`, `scripts/ci/local_ci.py`) runs every PR workflow step on a clean copy of each pushed commit, writes an HTML report and posts a `local-ci` commit status. The workflows run only by hand until the repo is public.
- **Skills bar (DECK-27):** under the left column, at the bottom of the deck, a row of the skills you can use live, grouped by class (Combat, Piloting, Bounty hunting, Smuggling, Leadership, Espionage, Slicer, Medical). A click sends the skill (KICK), or puts it in the command line when it needs a target (THROW ▸, FIRST AID ▸). The skills are the ones your `practice` lists. The class of each skill and its command come from LotJ's `slist all` and help syntax (`scripts/ui/build_skill_bar.py`), nothing per character. Passive skills, weapon skills, research and other learning, and crafting are left out.
- **Context menus instead of extra keys (UI-09):** a UX review (`docs/ui/ux-review-ui09.md`) moved the rare deck keys into menus. SAVE, RESEARCH, BANK, LOCKER and QUIT on the ground, and ACONFIG at the helm, sit in one MORE ▾ key. SCAN, FOLLOW and the pilot FACE key are gone: PEEK, the HERE row menu and the TARGET box send the same commands. A HERE row's menu adds TELL, SAYTO and GIVE. A CONTACTS row keeps targeting on a click and opens TARGET, FACE, COURSE AWAY and HAIL on its menu. Every menu opens on a right click, a long press and the ContextMenu key or Shift+F10.
- **Opt-in reports of unknown things (DATA-02):** after login the plugin asks once, in the interface language (pt-BR or English), whether it may note items and ship models it does not know yet (name, keywords, room number, planet). Off by default; `lotj-data on | off | list | send | clear` or `lotj-set data_reports` (also on the AUTO panel) changes it, and turning it off clears the list. `lotj-data send` prints links to pre-filled issues on the public GitHub repository that the player opens, reads and submits; the plugin sends nothing itself. Other players' names, tells, room text, custom ship names and the account email are never noted. The request and sheet for the LotJ staff are in `docs/data-request/`.
- **Star Wars map tileset (MAP-05, first pass):** `assets/map-art/lotj/` holds a tileset in the format of MudForge's Graphical RPG tilesets (`pack.json` plus a 16 x 16, 32-column `tiles.png`): three floors for every terrain name MudForge knows, wall tops and faces for walled ones, LotJ's own places (spaceport, hangar, cantina, ship, cockpit, space, Newbie Academy) and 11 place signs. Drawn by `scripts/map/sw_tileset.py` (code-drawn pixel art, no AI images); open `assets/map-art/lotj/preview.html` to see every tile. MudForge does not let a plugin or package set ground tiles yet (docs/mudforge-questions.md 3.5), so the client does not use it yet. `pack.json` maps DATA-02's room `sector`, area `theme` and room `services` to its tiles and signs (docs/map-tileset.md).
- **Interface language (I18N-01):** `lotj-lang auto | en | pt` picks English or Brazilian Portuguese, saved per character. `auto` (the default) follows the client's locale: Portuguese gives pt-BR, anything else English. A change relabels every LOTJ window at once. In pt-BR so far (I18N-02): the newcomer guide (its steps too), the launcher, the window dock, every pad's ✕/DOCK/OFF keys, the status bar, the event feed's toasts and toggle, the opponent panel, the ground map's title, the Datapad, Holocron, room panel and station console (keys, notes, readouts, aria-labels and their window commands), the deck's own chrome (legends, empty states, ship systems, radar, target, CHARACTER and AUTOMATIONS panels, window titles), and the deck view's keys, stations, RP LOG filters and tags, command-bar modes, exits, panes, dock, status bar items the deck's shortcuts and palette rows, the Comms Hub (tabs, combat stats, comlinks, route), the holomap and the map's place names; the rest follows. Terms: `docs/glossary-pt-BR.md`.
- **Deck on a phone and by keyboard (UI-01):**
  - under 720 px of width the deck shows one pane at a time: ROOM · RP LOG · MAP on the ground, HELM · RP LOG · RADAR aboard, picked on a tab bar under the command bar and the dock. Keys are 44 px tall, text is 11 px or larger, and labels read in Basic. The chosen pane is kept per character;
  - every key is reachable by Tab, with a focus ring in each console's own contrast-checked colour; Enter and Space press exit rows; the arrows move inside key grids and the THEME menu;
  - MudForge keeps the keyboard in its own prompt, so the deck has shortcuts too: Alt+Shift+Left/Right, R, L and M for the panes, Alt+Shift+T for the THEME menu and Alt+Shift+K for its keys. The same actions, and every console, are command palette rows (Ctrl+K). Both shortcuts take the keyboard from MudForge's prompt and show the focus ring; Alt+Shift+K with the THEME menu open lands on its console. They also work while the keyboard is inside the deck, where MudForge's macros don't reach;
  - on a phone the deck ends where MudForge's bottom bar starts (160 px above the bottom edge, against 92 px on a wide window), so the tab bar shows. `lotj-layout inset <px>` sets the inset for the current window's width.
- **Fixed deck (base UI):** the player's whole screen is the accepted Figma screen "FIG-03 · Full screen 1440" (node 19:1870, neutral theme). It is one locked widget over the window, laid out declaratively and re-fitted on `windowResize`.
  - **On the ground:**
    - a status bar with HP, MV and FORCE bars;
    - the room card (name, area, description, who and what is here);
    - exit rows (click = go, PEEK = `scan <dir>`);
    - ACTIONS (SEARCH, SCAN ▸, SIT/REST, FOLLOW ▸);
    - LOOKING AT;
    - the holo map with the places on this deck (click = walk).
  - **At the helm:**
    - a ship bar with HULL, SHLD, FUEL, SPD and HYPER READY;
    - station tabs and pilot keys (LAUNCH, LAND, FACE, COURSE, SPEED, AUTOPILOT, AUTOTRACK, ACONFIG);
    - CALCULATE and HYPERSPACE;
    - SHIP SYSTEMS;
    - the radar 3D with its contacts (click = target) and RADAR / PROX / CHAFF;
    - the target panel (TARGET, FACE, weapon, FIRE).
  - **In the centre, the RP LOG:** the own terminal with a time stamp per line; chat lines get their channel bar, tag and speaker. ALL / SAY / TELL / CLAN / CN / OOC filter it, with unread counts.
  - **At the bottom:** a command bar (TAB cycles CMD / SAY / EMOTE / OOC; ↑/↓ history) and the window dock (datapad, comlink, inventory, map), whose windows float and never dock.

  A ▸ key puts its command in the bar for its argument. Panels without a game source (crew, autopilot config, looking at) show their empty state. MudForge's own terminal, chat, party, status and map widgets are hidden while it is on, and the room description leaves the log. `lotj-layout unlock | lock | reset` frees or relocks it; `lotj-set deck off` returns to MudForge's widgets.
- **Holomap:** our own map window, a blue isometric hologram. It shows the rooms of your current area and floor from MudForge's map, with exits as lines, your room pulsing and a fading dotted trail of your last 3 steps. It also has floor keys, the room name on hover, the amenity symbols (Hotel H, Bank B, ...) and a translucent **LEGEND** button that shows the legend on hover. Click a room to walk there (`map_click_walk`). The **MAPA** key and `lotj-map` open it; `lotj-map native` opens MudForge's own map. It is a floating window that never docks: drag it by its head, resize it from its edges.
- **Starter map:** on the map's first load, the rooms of the upstream LotJ Mudlet UI `starter-map.dat` (Ring of Kafrene, 173 rooms) are merged into MudForge's map when they are missing, as the upstream mapper does for an empty map. `scripts/map/build_starter_map.py` generates `src/domain/starter-map.lua` from MudForge's export of that file.
- **Own terminal component:** the game's scrollback in colour (ANSI 16, 256 and truecolour) on the neutral console's amber CRT, for the deck's centre panel. The deck's command slot calls its `submit` and 100-command `history` hooks. Commands run as if typed, so aliases and `;` stacking still apply. The line after a `Password:` prompt is hidden and never echoed or kept.
- **Room description leaves the terminal after a move:** LotJ sends `Room.Info` after the room text, so the description was already printed when the room panel recognised it. Each line in the terminal now has an id, and the room panel takes back the lines it claims.

### Changed
- **Phones read the chat (UI-18):** on a narrow deck the top bar is one line (MUDFORGE and THEME become icons), the RP LOG filters slide on one line, the log is 14 px, and the dock and skills sit in a drawer that the ⋯ key on the command bar opens. On a 375 x 812 phone the chat goes from 255 to about 400 px.
- **Command outcome (DECK-29):** a sent command keeps the command colour; how it went is a green, amber or red bar after the grey stroke.
- **Phone type and top bar (UI-18):** on a phone the deck uses JetBrains Mono with its real bold (no more thin Share Tech Mono or a smeared fake bold), labels are 12 px with no emboss, HP and MV stack in one column, and the ◱ ? ⚙ icons are 36 px without frames. Game tables (WHO) wrap at 12 px instead of shrinking to 6 px, and the MAP's floor keys are 44 px.
- **A tighter phone deck (UI-18):** boxes, chat lines and the bottom bar pad 4 px; the ROOM pane and LOOKING AT read at 13 px and the room text fills the free space. The exits sit closer to their well (2 px), the room column's boxes and action keys are 4 px apart, and an exit, an action key or a tab key has margins under 40 % of its text (24 and 25 px rows around an 18 px line; the keys read at 13 px). The command bar, its ⋯ key and the drawer keys at the bottom are 25 px too.
- **Bold is the bright colour:** the game sends almost every colour bold, so the whole log was bold. A basic colour now shows bold as its bright shade, as in xterm, and real bold stands out again.
- **Broadcasts on a phone:** the waiting chips are one projector icon with +N in the top bar, and a projection has its own ✕.
- **Design in the local HTML, not Figma:** the deck preview shows every faction console (`deck.html#helm:sith`), and the console-card and phone generators (`scripts/ui/cards/`) draw into one local page, `cards.html`. The design map is `docs/ui/design-nodes.json`, and the catalog's `figma_node` is now `design_node`.
- **Console look everywhere:** the Navigation, the Comms Hub and the status bar now wear the same console as the kit windows. Text is green phosphor on a dark CRT with scanlines, headers are hull-coloured strips with lit square keys, the type is mono, and the native title bar is painted as the hull (`src/adapters/ui/lotj-console-skin.lua`).
- **Room hints (ROOM-07):** commands that a room's text tells you to type ("typing HAIL by itself", "use hail hotel", "type 'HAIL (LOCATION)'") become amber keys under the room description. A key sends the command, or fills the command bar when the command needs a place. Only verbs from LotJ's help count (`src/domain/command-words.lua`, generated by `scripts/ui/build_command_words.py`), and directions stay on the exit rows.
- **HAIL screen (ROOM-06):** a bare `hail`, from the HAIL key or typed, opens its own floating window with the destinations instead of a list in the RP LOG; clicking one sends `hail <place>`. REFRESH asks again, and a refusal (indoors, no taxis) shows as a note.
- **REST/WAKE toggle (DECK-26):** the SIT/REST key is one blue REST/WAKE toggle that keeps its slot: REST while up, a lit WAKE while resting (stands you up) or asleep (wakes you). It no longer turns into an amber STAND key that reshuffled the actions.
- **Room panel exits:** each exit key shows only the destination room. LotJ's `Room | Area` name is cut at the `|`, and the full name shows on hover.

- **Bot (`lotj-bot`, UTIL-01/02):** autoresearch, study, ponder and a loop for the other skills HELP BOTTING allows, always under the game's `bot` command; pauses at its time limit and resumes when allowed.
- **Skills hide actions (DECK-5):** a `practice` status probe at login reads the learned skills (format recorded live on LotJ); an action that needs a skill you lack is hidden. SEARCH needs `search`.

### Fixed
- A broadcast's projection is drawn over the waiting chips, which hide while it shows (six chips covered its text).
- The ◈ DECK key follows the window: a window that shrank to a phone left it off the screen, with no way back to the deck.
- The room's area is named once when the game pads it with a space ("RING OF KAFRENE · RING OF KAFRENE").
- HERE no longer lists the game's [INFO] and [WARINFO] notices.
- **The map says when a room has no map data:** in a room the game sends no Room.Info for (read from its text), the holomap shows "NO MAP DATA FOR THIS ROOM · LAST KNOWN PLACE SHOWN" instead of sitting on the old room silently. A bare `look` there also moves the card to it, even right after a reload.
- Skills bar (DECK-27): `practice <class>` adds that class to the learned skills instead of replacing them, so the bar no longer shrinks to one class.
- **Room card in rooms without GMCP (live, Newbie Academy):** some rooms send no Room.Info ("TRAINING: Basic Commands"), so the card kept the last room and the text went to the RP LOG. When an "Obvious exits:" block follows the title a known exit named, the card now takes that room from its text: the trimmed title, the description, the exits and what is here. The map keeps its last place (no room number). A late Room.Info for that room keeps the text read.
- **HERE names take only a skin colour (ROOM-08):** a name in HERE is tinted only when the game's text names the person's skin, fur or scale colour ("a blue-skinned Twi'lek"). A row's own game colour is not a skin colour, so without a skin word the name keeps the console's colour (the user's rule).
- **HAIL screen reads the live list (ROOM-06):** LotJ answers a bare `hail` with "[*] Place [*]" rows under a boxed header and no closing line. The places are read from those rows, the header and rule never show as rows, the first unrelated line ends the list (and stays in the RP LOG), and with no destinations the window shows only its empty note.
- **HERE follows who comes and goes (ROOM-09):** when someone arrives or leaves ("Dax Morrow arrives from the south.", "Dax Morrow leaves north."), or a thing is dropped, picked up or decays, the room card's HERE list changes at once, without a new `look`. An arrival shows as "<name> is here." until the next look. LotJ sends no GMCP for the room's people, so the lines are read.
- **Ground deck, live test 2026-12-03:**
  - SIT/REST follows LotJ's own posture lines (sit, sprawl, slump, drift into slumber, wake to your feet, stand up);
  - a room with the same name as the last one (Shadowhaven Hotel Lobby) keeps its description, HERE list and exits;
  - the deck's HERE rows open the room menu (look, glance, consider, follow, get, kill) and a refused move jolts the ROOM column;
  - LOOKING AT: SAYTO / TELL / GIVE only for another person, your own name when you look at yourself, no empty `Bare` slots;
  - CM opens and closes the Comms Hub, inside the window and away from its key; the bare pads (Comms Hub, Navigation) have a ✕;
  - datanet, changes, mail and note lines are links in the RP LOG too;
  - `/lotj-paste` and the room menu fill the deck's command line while the deck is on;
  - coming back from MUDFORGE to DECK keeps the RP LOG; plugin commands echo there wherever they were typed;
  - the deck map follows your room once it leaves the centre of the view.
- **Ground deck, re-test 2026-12-03:**
  - `/lotj-paste` keeps its text: the deck bar clears its line before it sends, and MudForge's own prompt gets the text once it has cleared itself;
  - every floating pad (Datapad, Holocron, Holomap, station console) has a ✕ in its top strip, and their dock keys open and close them;
  - the ✕ keys take a 44 px touch target; the SIT/REST key no longer trusts a posture stored before a reload;
  - a long room description scrolls inside the ROOM card (at least five lines show), so the HERE list stays in view;
  - the ✕ keys sit left of MudForge's invisible settings gear, which took their clicks, and the ◈ DECK window has no ✕ over its key.
- `lotj-debug echo` lists the last commands the RP LOG echoed and whether the deck page was sent them, to tell where a missing echo was lost (live 2026-12-03: `/cgradient` and `/lotj-paste` typed in the deck bar showed none).
- Live check on LotJ (web client): the login password is no longer echoed (#87); the full deck keeps MudForge's terminal shown, without which no game line reached the RP LOG (#88); LotJ's `Health: … Movement: …` prompt ends the room listing (#89); LOOKING AT keeps the whole answer up to the prompt and the panels join wrapped lines (#90); a reload or update replays the stored GMCP (#91); key commands echo and run as typed (#92); narrow windows keep the RP LOG readable (#93).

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
