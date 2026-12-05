# LotJ-MudForge-Plugin

Legacy of the Jedi companion plugin for the MudForge NextGen runtime.

## Install

1. Download `LOTJ-Companion-X.Y.Z.zip` from the
   [latest release](https://github.com/maxjonata/LotJ-MudForge-Plugin/releases/latest).
2. Optional: check it against `LOTJ-Companion-X.Y.Z.zip.sha256`
   (`shasum -a 256 -c` on macOS, `Get-FileHash` on Windows).
3. In MudForge, open **Plugin Manager**, import the ZIP into your LotJ world and
   turn the plugin on.

The ZIP uses MudForge's native multi-file plugin layout; it is not an `.mfp`
server package. Don't import GitHub's **Download ZIP** archive or paste
`src/lotj.lua` on its own: the main script needs its Lua modules. To update,
import the newer ZIP over the installed plugin; your settings survive. See
[docs/INSTALL.md](docs/INSTALL.md) for updating, recovering after a bad update
and building the ZIP yourself, and [CHANGELOG.md](CHANGELOG.md) for what changed.

## License

[MIT](LICENSE) © 2026 Sympath.

## Developers: load the source in the Plugin Editor

Use a MudForge client with multi-file plugin support and a disposable,
disconnected test world. The plugin tries to apply the **LOTJ Holocron** theme
when it starts, so don't use a world whose layout or appearance you want to keep
unchanged.

1. Open **Plugin Manager → Editor** and start a new plugin draft. Copy the
   contents of [`src/lotj.lua`](src/lotj.lua) into the **main script**, keeping
   its `plugin` metadata (`LOTJ Companion`, `1.1.0`). Do not add `lotj.lua` as
   a module.[1]
2. In the same draft's **Files** panel, add the following files. Copy the
   contents from the same checkout and make sure the saved paths match exactly,
   including case and a single `.lua` extension (the editor can append it).[1]
   - [`src/adapters/ui/lotj-status-bar.lua`](src/adapters/ui/lotj-status-bar.lua)
   - [`src/adapters/ui/lotj-comms-hub.lua`](src/adapters/ui/lotj-comms-hub.lua)
   - [`src/domain/chat-line.lua`](src/domain/chat-line.lua)
   - [`src/adapters/ui/lotj-ground-map.lua`](src/adapters/ui/lotj-ground-map.lua)
   - [`src/domain/ship-position.lua`](src/domain/ship-position.lua)
   - [`src/domain/radar-scan.lua`](src/domain/radar-scan.lua)
   - [`src/domain/public-galaxy.lua`](src/domain/public-galaxy.lua)
   - [`src/application/scrapper-cockpit.lua`](src/application/scrapper-cockpit.lua)
   - [`src/domain/target-lock.lua`](src/domain/target-lock.lua)
   - [`src/application/target-cockpit.lua`](src/application/target-cockpit.lua)
   - [`src/adapters/ui/lotj-scrapper-cockpit.lua`](src/adapters/ui/lotj-scrapper-cockpit.lua)
3. Only after all eleven files are in place, use **Save & Run** (`Ctrl+Enter`)
   to save and enable the plugin. Check **Problems** and **Console** before
   testing any widgets. A `loadModule/dofile` error naming a missing file means
   you should check the exact path in **Files**, not add a second plugin.[1]

The `loadModule` paths are relative to the plugin, not your working directory.
The HTML widgets embed their markup and styles in Lua; the standalone HTML
and CSS files in the checkout are not needed for this workflow.

## Build and import the preview ZIP

Releases: see [docs/INSTALL.md](docs/INSTALL.md) to install, update and recover, and
[CHANGELOG.md](CHANGELOG.md) for what changed. A `vX.Y.Z` tag publishes the ZIP
through `.github/workflows/release.yml`.

From the repository root with Python 3:

```sh
python3 scripts/build_preview_zip.py LOTJ-Companion-preview.zip
```

Open **Plugin Manager** in a disposable, disconnected test world and import the
generated `LOTJ-Companion-preview.zip`. Then follow the smoke checklist below.
The previous preview was imported into MudForge 2.0.6762 and confirmed to
show live HP and movement. Use the checklist below when testing a new ZIP.

MudForge's **Plugin Manager** can import a native multi-file plugin ZIP with
one root script and a same-named directory holding the modules. For example, a
`LOTJ Companion.zip` would contain these entries at its root, with no enclosing
repository folder:[1]

```text
LOTJ Companion.lua
LOTJ Companion/src/adapters/ui/lotj-status-bar.lua
LOTJ Companion/src/adapters/ui/lotj-comms-hub.lua
LOTJ Companion/src/domain/chat-line.lua
LOTJ Companion/src/adapters/ui/lotj-ground-map.lua
LOTJ Companion/src/domain/ship-position.lua
LOTJ Companion/src/domain/radar-scan.lua
LOTJ Companion/src/domain/public-galaxy.lua
LOTJ Companion/src/application/scrapper-cockpit.lua
LOTJ Companion/src/domain/target-lock.lua
LOTJ Companion/src/application/target-cockpit.lua
LOTJ Companion/src/adapters/ui/lotj-scrapper-cockpit.lua
```

`LOTJ Companion.lua` is a copy of `src/lotj.lua`; each module keeps its
path inside the matching directory. This native ZIP layout
is not the `.mfp` server-package format.[1]

## Manual smoke checklist

These are checks to run in the client, not results. No LOTJ login is needed
for the initial load and display checks.

1. In a fresh test world, check that the plugin is enabled, that startup reports
   no `PLUGIN ERROR`, and that **LOTJ Status Bar** renders its initial HP and MV
   labels and `0/0` values. Those defaults do not establish that GMCP works.
2. Type `/lotj-nav` to open **LOTJ Navigation**. `/lotj-cockpit` also works.
   In **Map**, select **Open ground map** to show the native ground map.
   **Comms** opens the separate Comms Hub. **Galaxy** lists the systems
   and their coordinates (the public catalogue offline). Use **Fit** if an older saved layout leaves
   the panel too small to see the radar.
3. On **System**, check the range buttons and the separate X, Y, and Z axes.
   While disconnected, **Radar** and **Proximity** show a connection notice.
   In a ship cockpit or turret, click **Radar** and check that the objects in
   the completed readout appear at their relative positions. **Proximity**
   sends the game's text readout to the terminal.[2] Click a ship contact to
   open the target panel, then check that **Target** warns once before sending
   `target <ship>`, and that **Face** and **Fire** send one command each.
4. Disable the test plugin when finished. Check that its widgets are no longer
   active, and restore your previous theme if the preview changed it.

## Settings (`lotj-set`)

`/lotj-set` lists every switch with its state. `/lotj-set <setting> on` or
`off` changes one, and `/lotj-set <setting>` toggles it. Settings are saved per
world (per character) with MudForge's `saveTable`, so each character keeps its
own. Unknown or old values fall back to the defaults.

| Setting | Default | What it does |
|---|---|---|
| `auto_radar` | on | Sends one `radar` after launch and hyperjump (NAV-04) |
| `auto_tabs` | on | Switches Navigation to System on launch and Map on leaving the ship (NAV-06) |
| `gag_blanklines` | off | Hides empty lines from the game (UTIL-09) |
| `numpad_movement` | off | Moves with the number pad (ROOM-05) |
| `numpad_scanning` | off | Ctrl+number pad scans that direction (ROOM-05) |
| `chat_tab_keys` | off | Alt+1..0 opens a Comms Hub tab (COMMS-03) |
| `aurebesh` | on | Console key labels in Aurebesh (Basic on hover); off shows Basic at once |
| `clickable_links` | on | Datanet, changes, mail and note lines become links (ONB-04) |
| `session_log` | off | Writes every game line to a log file of the day (UTIL-08) |

On each connection the plugin also asks the server for the `Ship` and
`Galaxy` GMCP packages once (`Core.Supports.Set ["Ship 1", "Galaxy 1"]`, as the
community Mudlet UI does), so `Ship.Info`, `Ship.System` and
`Galaxy.Systems` arrive without a manual step (FND-04).

## Bot (`lotj-bot`)

LotJ's HELP BOTTING allows automation away from the screen only for buildship, decrypt_file, develop, encrypt_file, makearmor, ponder, research, secure, slice and study, and only under the game's `bot` command (2 hours, then a 30-minute cooldown). `lotj-bot` automates only those skills, sends `bot start` first, pauses at "Botting time limit reached." and resumes with `bot start` at "You may now bot again.".

- `lotj-bot research`: reads `practice`, then researches every skill under 90% (research first), moving on when books can't teach more. Stand in a library.
- `lotj-bot study <object>` and `lotj-bot ponder`: repeat after each attempt.
- `lotj-bot loop <command> = <done line>`: repeats an allowed skill each time the game sends the line you give (for buildship, makearmor, develop, slice, ...).
- `lotj-bot continue`, `lotj-bot stop`, `lotj-bot status`.

Without `bot`, you must be at the screen to answer a staff bot check: `lotj-bot stop` does not end the game's bot flag (`bot stop` does).

## Own terminal

`src/adapters/ui/lotj-terminal.lua` is the deck's centre panel, not a window
of its own. It shows the game's lines with their colours (ANSI 16, 256 and
truecolour) on the neutral console's amber CRT. The deck puts its `css`,
`markup` and `script` in the deck page, forwards the `term.*` page messages
to `handle(event, data)` and passes its window post to `attach(post)`.

The deck owns the command slot. Its page calls `LotjTerminal.submit(text)` on
Enter and `LotjTerminal.history("up"|"down", current)` for the last 100
commands. A command runs as if typed in MudForge (`executeCommand`), so
aliases, `;` stacking and plugin commands such as `lotj-set` work. After a
`Password:` prompt, `LotjTerminal.onSecret(true)` tells the deck to hide the
input. That line is neither echoed nor kept in the history.

Lines the plugin hides, such as the room description shown in the room panel,
never appear. LotJ sends `Room.Info` after the room text, so the description
is already on screen when the panel recognises it. The panel then takes those
lines back out of the terminal by their ids.

It shows only game lines. MudForge's notices, plugin messages and command
output (`print`, `hyperlink`, a command's returned text) still go to
MudForge's terminal, and the game's blank lines are not passed to plugins.

## Current limits

- **Status bar:** The layout includes HP, movement, a conditional Force gauge,
  and ship and opponent rows. HP and movement have been checked in a live
  client session. The opponent row receives the name without colour codes and
  `percent` from `Char.Enemy`; it still needs a live combat check.
- **Comms Hub:** Recognized Local, CommNet, Clan, Broadcast, OOC, Tell, and
  Imm lines appear in All and their channel tab. The hub keeps the most recent
  250 lines per tab and resets history on a new connection. Opening a channel
  clears its unread count. The terminal keeps the original line. Offline tests
  use formats from the [community chat triggers](https://github.com/LotJ/lotj-mudlet-ui/blob/dc6ae9c471c6aa8e4dcfdb4814b79a4cc0c3753c/src/triggers/chat/triggers.json).
  Live channel verification, Debug, and autopilot are pending.
- **Combat stats (HUD-03):** The comms hub **Stats** tab counts your hits,
  misses, dodges and hits taken from the lines the community
  [combatstats package](https://github.com/LotJCommunity/LOTJ-Mudlet-Scripts)
  matches. Damage taken is the sum of HP drops in `Char.Vitals`. It shows
  average damage, accuracy, dodge rate and average damage taken. Type
  `combatstats` (or `combatstats print`) to see the same numbers in the
  terminal, and `combatstats clear` to start over. Kills are not counted,
  because the package has no kill line. Not yet checked against real combat.
- **Event feed (HUD-02):** A see-through panel above the status bar shows your
  damage, MISS, DODGE and damage taken as floating numbers, flashes when you
  are hit, and shows flight events (launch, hyperjump, chaff, leaving the ship)
  and connection changes as toasts. A repeated event within 4 seconds counts up
  (×2, ×3) instead of adding lines. **Hide terminal** (or `lotj-feed terminal`)
  hides MudForge's terminal and shows it again; MudForge ignores this on a
  phone. Not yet checked in MudForge.
- **Opponent panel (HUD-04):** A small panel opens when `Char.Enemy` names an
  opponent and closes when the fight ends. It shows the name without colour
  codes, a health bar, and buttons for direct combat commands from the LotJ
  help: **Kick**, **Bash**, **Disarm**, **Gouge**, **Flurry** and **Flee** (one
  command per click). Commands that need a target name, such as `kill`, are not
  buttons, because `Char.Enemy` gives a display name and not the keyword the
  game expects. Not yet checked in MudForge.
- **Holomap:** the **MAPA** key and `lotj-map` open our own map, a blue
  isometric hologram of your current area and floor read from MudForge's map:
  exits as lines, your room pulsing, a fading dotted trail of your last 3
  steps, floor keys, the room name on hover, amenity symbols, and a translucent
  **LEGEND** button that shows the legend on hover. Click a room to walk there
  (`map_click_walk`). On the map's first load the upstream LotJ Mudlet UI
  starter map (Ring of Kafrene) is merged in when its rooms are missing.
  `lotj-map native` opens MudForge's own map. It is a floating window: drag it
  by its head and resize it from its edges; it never docks into the tiled
  layout. Not yet checked in MudForge.
- **Ground Map:** MudForge tracks the player's room. Text captures and map
  refreshes leave the native cursor in place. Offline fixtures cover room
  changes, click targets, and the resize handler. Live tracking still needs a
  client check.[1]
- **Navigation:** **System** projects relative X/Y/Z onto an isometric radar.
  The range buttons filter by three-dimensional distance. Select a dot or
  contact to inspect its height difference. **Radar** processes a complete
  manual readout using the format observed in the community Mudlet package.[3]
  The terminal protocol carries no request ID. The plugin waits briefly for
  trailing contact rows and discards late rows while a timed-out scan drains.
  A scan displays at most 256 contacts and reports truncation. After a known
  system change, request Radar to establish the new origin before live
  coordinates resume. The successful ship scan path still needs a live LotJ
  check. **Galaxy** (GAL-02/03) draws `Galaxy.Systems` once the game sends it,
  each system bordered in its government's colour, and until then the public
  catalogue verified on 2026-11-27.[4] It highlights the `Ship.System` position
  and the system of the `Room.Info` planet. Right-click a system for
  `calculate 'X Y'` and, per planet, `showplanet "P"`, `resources` and `ai`
  (one command per choice, as the upstream galaxy map). Your own markers
  (GAL-01) are typed commands that never reach the game, saved per world:
  `gmap add "Hidden Base" -50 75` adds or moves one, `gmap list`,
  `gmap remove "Hidden Base"` and `gmap clear`; a marker's right-click menu
  also has **Delete marker**. Not yet checked in MudForge. **Map** opens MudForge's native map in its own widget.
- **Target cockpit (NAV-08):** Clicking a radar ship selects it. The panel shows
  distance, bearing, elevation and ΔX/ΔY/ΔZ, and the radar draws a reticle.
  **Target**, **Face** and **Fire** (best weapon or one of the eight weapon
  types in HELP FIRE) each send one documented command. Because HELP TARGET
  calls targeting an aggressive act, **Target** asks for a second click per ship.
  The help documents no reply messages, so the panel shows "Target sent ·
  unconfirmed" instead of a confirmed lock. Geometry uses the last radar
  readout, and a ship missing from a new readout is shown as lost. Whether we
  are in an enemy's sights (NAV-09) is still under research.
- **Flight events (NAV-04..07):** The plugin reads the same game lines as the
  community Mudlet UI triggers. Launch, inaugural launch and `Hyperjump
  complete.` each request one Radar readout (`auto_radar`). Launch shows
  **System** and `You exit the ship.` shows **Map** (`auto_tabs`).
  `[Status]: Hyperspace calculations have been completed.` lights the
  **Hyper** key, which sends `hyper`; a completed jump, a new launch or leaving
  the ship turns it off. A chaff burst shows a pulsing **CHAFF** badge until
  the game reports the chaff cleared, or for 20 seconds at most, as upstream
  does. These lines still need a live flight check (DEV scenario
  `flight_events`).
- **Keys (ROOM-05, COMMS-03):** With `numpad_movement` on, number pad 1-9
  move (5 is free), minus goes down and plus goes up. With `numpad_scanning`
  on, Ctrl plus the same keys sends `scan <direction>`, and Ctrl+5 sends `l`.
  With `chat_tab_keys` on, Alt+1..Alt+0 open the Comms Hub on tab 1..10 (All,
  Local, CommNet, Clan, Broadcast, OOC, Tell, Imm, Stats, AutoPilot). The
  bindings are the upstream Mudlet keys, made with `addMacro` and typed as
  commands, so your aliases still apply; a key you bound yourself in Settings
  wins. Unread badges pulse on each new line, and the hub writes nothing to the
  terminal.
- **Comlinks (COMMS-02):** The plugin reads the same lines as the upstream
  Mudlet comlink triggers (`You tune X to channel N.`, `You set X to encryption
  code N.`, `X Frequency:N Encryption:N` and equipment lines with
  `(Channel: N) (Code: N)`) and keeps each comlink's channel and code for the
  character named by `Char.Info`, saved per world. The Comms Hub's
  **Comlinks** tab lists them. `comlinks` lists them in the terminal,
  `comlinks note <comlink> "text"` adds a note, `comlinks notes`,
  `comlinks delete <comlink>` and `comlinks reset`. Nothing is sent to the
  game. Not yet checked in MudForge.
- **Clickable game lines (ONB-04):** With `clickable_links` on (the default),
  a line with a datanet address (`haven:/news/`, `"Two Words":/path/`), a
  `changes` number, or a row of a `mail`/board list (after its
  `ID | SENDER | ... | SUBJECT` header) is reprinted as one underlined link that
  sends `datanet X`, `changes N`, `mail read N` or `note read N`, as the
  upstream Mudlet triggers do. A line with several addresses lists them all in
  its right-click menu. The reprinted line loses the game's colours, and a line
  containing `$` is left alone because MudForge would read it as a colour code.
  Not yet checked in MudForge.
- **Daily session log (UTIL-08):** With `session_log` on, each game line is
  appended as `[HH:MM:SS] text` to `lotj-log-YYYY-MM-DD.txt`, a plugin file
  saved with the world (`appendPluginFile`), so each day gets its own file, as
  the upstream Mudlet UI restarts its log at midnight. `lotj-log` shows today's
  file; open it from the session tab's File Manager. A failed write is reported
  once. MudForge's own Settings → Logging also records sessions. Not yet
  checked in MudForge.
- **Terminal tools (UTIL-07, UTIL-09):** `gradient "text" [n] [rgb|hsv|lab]
  <colours>` sends the text with the game's 24-bit colour codes (`&#rrggbb`
  per character, a new colour every `n` characters), blending two or more
  colours given as `#rrggbb` or a three-digit code from 000 to 255.
  `cgradient` sends the same text to `colorcheck` so you can preview it first.
  The colour math is ported from the community Mudlet gradient script, and the
  three-digit codes use the standard xterm palette. `gag_blanklines` hides empty
  lines with a regex trigger (`omitFromOutput`). Copy with colours is not
  available: the MudForge guide has no API for reading a mouse selection or
  writing to the clipboard.
- **Datapad (DATA-01):** `lotj-datapad` opens the device. Each key sends one
  `datamem`/`datastat` line from the game's help; replies stay in the main
  window. What it shows and where each piece of data comes from:
  [docs/datapad-holocron.md](docs/datapad-holocron.md).
- **Holocron (ONB-03):** `lotj-holocron [topic]` lists every public help topic
  by category. IN-GAME HELP sends `help <word>`; OFFICIAL PAGE prints a link
  to the official help page. Only the index is in the plugin, never the help text.
- **Tutorial (ONB-01):** opens on the first load in a world and teaches the
  basics (look, move, score, talk, help) with buttons that send or prefill real
  help commands. Skip it any time; `lotj-tutorial` resumes it and
  `lotj-tutorial restart` starts over. See [docs/tutorial.md](docs/tutorial.md).

## Offline development checks

From the repository root in Bash, with Git, Lua 5.1 and/or 5.4 (`lua` and `luac`), Node.js, and Python 3. MudForge runs Lua 5.1, and CI runs every Lua check on both versions:

```sh
git ls-files -z -- 'src/*.lua' | xargs -0 -n 1 luac -p
lua tests/run.lua --coverage
lua tests/coverage.lua
node tests/comms_hub_widget.js
node tests/scrapper_cockpit_widget.js
node tests/target_cockpit_widget.js
python3 tests/ci/gmcp/test_validate.py -v
python3 scripts/ci/gmcp/validate.py src
python3 tests/test_combat_regex_fixtures.py -v
python3 tests/test_build_preview_zip.py -v
```

`tests/run.lua` runs every tracked `tests/**/*_spec.lua` in its own process and
exits non-zero if any fails; pass a substring to run a subset
(`lua tests/run.lua cockpit`). Specs load modules with a custom environment
through [`tests/support/load_env.lua`](tests/support/load_env.lua), which works
on Lua 5.1 and 5.4.

`--coverage` records which `src/` lines the specs run; `tests/coverage.lua`
prints per-file line coverage and fails if the total drops below this Lua
version's floor in [`tests/coverage-floor.txt`](tests/coverage-floor.txt).
Executable lines come from `luac -l -l` (set `LUAC` if the compiler has another
name). When a change raises coverage, run `lua tests/coverage.lua --update` on
each version and commit the new floor; the floor never goes down. Specs that
need the client use the recording host in
[`tests/support/fake_host.lua`](tests/support/fake_host.lua).

The [widget smoke](tests/ui_scaffold_smoke_spec.lua) stubs the host calls and does
not run `src/lotj.lua` or the embedded JavaScript. The
[ground-map regression](tests/ground_map_triggers_spec.lua) supplies fixture captures
and does not run the client, its regex engine, or a live mapper. Neither test
establishes that the plugin loads in MudForge. The regex suite exercises Python
`re`; the ZIP suite verifies packaging, not client import. See the
[architecture guide](docs/architecture.md) for module boundaries.

The [cockpit regression](tests/scrapper_cockpit_spec.lua) exercises module loading,
GMCP dispatch, grouped terminal readouts, the HTML message interface, and
manual scan requests against a stubbed host. The JavaScript test checks the
view controls and projection of different elevations.

## Credits

- List icons: [game-icons.net](https://game-icons.net) by Lorc, Delapouite and contributors,
  [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) (a subset embedded by
  `scripts/ui/embed_icons.py`).
- Aurebesh AF Canon font by AurekFonts, CC-0.

## Sources

[1] https://mudforge.org/docs/ai-plugin-guide.md — MudForge — AI Plugin & Library Authoring Guide

[2] https://www.legendsofthejedi.com/help?topic=SPACE+SHIP+SHIPS+FLIGHT — Legends of the Jedi ship command help

[3] https://github.com/LotJ/lotj-mudlet-ui/tree/dc6ae9c471c6aa8e4dcfdb4814b79a4cc0c3753c/src/triggers/system-map — LotJ Mudlet radar readout patterns

[4] https://www.legendsofthejedi.com/galaxy-map — Public galaxy map
