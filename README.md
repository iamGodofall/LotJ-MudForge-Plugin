# LOTJ Companion

A [MudForge](https://mudforge.org) plugin for
[Legends of the Jedi](https://www.legendsofthejedi.com), the Star Wars MUD. It
turns the client into a starship and datapad console: a full-screen deck with
the room, the RP log and the map on the ground, and the helm, a painted
cockpit canopy, a 3D radar and the target panel aboard. It works on a desktop,
a tablet and a phone, in English or Brazilian Portuguese.

![The deck at the helm: ship systems, cockpit canopy, RP log, radar and target](docs/images/deck-helm.webp)

| Cockpit with painted canopy (Republic theme) | Radar and contacts |
| --- | --- |
| ![The Republic cruiser canopy with contacts in view](docs/images/cockpit-canopy.webp) | ![The 3D radar with three contacts and the contact list](docs/images/radar.webp) |

| Galaxy map | Phone layout |
| --- | --- |
| ![The galaxy map in the Navigation window](docs/images/galaxy-map.webp) | ![The deck on a 375 px phone: canopy and RP log](docs/images/phone.webp) |

## Features

**Ship and flight**
- Ship bar with hull, shields, fuel, speed and HYPER READY, from GMCP `Ship.*`.
- Pilot keys that follow the ship state: launch, land, course, speed,
  autopilot, autotrack, calculate and hyperspace.
- A painted cockpit canopy for every theme, with the stars, speed streaks,
  reticle and contacts showing through the glass.
- Automatic radar after launch and hyperjump, and the chaff badge.

**Radar and contacts**
- 3D radar with contacts by bearing and height; click one to target it.
- Contact menus: target, face, course away, hail.
- Target panel with TARGET, FACE, weapon choice and FIRE.

**Galaxy map**
- Systems from `Galaxy.Systems` (or the public galaxy map offline), with
  right-click `calculate` and `showplanet`.
- Your own markers with `gmap add | list | remove | clear`, saved per world.

**Ground and room**
- Room card with name, area, description, who and what is here; it follows
  arrivals and departures without a new `look`.
- Exit rows (click to go, PEEK to scan), room actions, LOOKING AT, and keys
  for commands a room's text tells you to type.
- Holomap: an isometric hologram of your area with a click-to-walk route,
  plus the community starter map.
- Skills bar with the skills you know, grouped by class.

**RP LOG and comms**
- The game's lines in colour with time stamps; chat lines get their channel,
  tag and speaker. Filters for SAY, TELL, CLAN, CommNet and OOC with unread
  counts.
- Command bar that cycles CMD / SAY / EMOTE / OOC, with history.
- Comms Hub with channel tabs, comlink codes per character and combat stats.
- Clickable datanet, changes, mail and note lines.

**Datapad and Holocron**
- Datapad keys for the game's `datamem` and `datastat` commands.
- Holocron: every public help topic by category, with in-game and official
  help links.
- A guided tutorial for new players that you can skip and resume.

**Themes**
- 18 consoles (Republic, Jedi, Empire, Rebels, Mandalorians, Hutts,
  Black Sun and more), each with its own colours and canopy.
- Key labels in Aurebesh with Basic on hover, or in Basic.

**Phone and tablet**
- Under 720 px the deck shows one pane at a time (ROOM, RP LOG, MAP on the
  ground; HELM, RP LOG, RADAR aboard) with 44 px keys.
- Keyboard shortcuts and command palette rows for every pane and console;
  menus open on right click or long press.

**Languages**
- English and Brazilian Portuguese (`lotj-lang auto | en | pt`); `auto`
  follows the client's locale.

Settings, commands and current limits: [docs/USAGE.md](docs/USAGE.md). What
changed in each release: [CHANGELOG.md](CHANGELOG.md).

## Install

### From the repository URL (recommended)

1. In MudForge, open **Plugin Manager → Repositories → Add Repository**.
2. Paste `https://github.com/maxjonata/LotJ-MudForge-Plugin`, press
   **Validate Repository**, then **Add Repository**.
3. Find **LOTJ Companion** in the repository's plugins and install it. MudForge
   asks to confirm, because a repository you add is untrusted until you mark
   it trusted.
4. Turn the plugin on in your LotJ world.

MudForge checks the download against the SHA-256 in [plugins.json](plugins.json).
New releases show in Plugin Manager's **Updates** tab.

### From the release ZIP

1. Download `LOTJ-Companion-X.Y.Z.zip` from the
   [latest release](https://github.com/maxjonata/LotJ-MudForge-Plugin/releases/latest).
   Optional: check it against the `.zip.sha256` file next to it.
2. In MudForge, open **Plugin Manager**, import the ZIP into your LotJ world
   and turn the plugin on.

Don't import GitHub's **Download ZIP** archive or `src/lotj.lua` on its own:
the main script needs its modules. Updating, recovering after a bad update and
building the ZIP yourself: [docs/INSTALL.md](docs/INSTALL.md).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for the workflow, tests and releases,
and [docs/architecture.md](docs/architecture.md) for the module boundaries.

## Credits

- List icons: [game-icons.net](https://game-icons.net) by Lorc, Delapouite and contributors,
  [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) (a subset embedded by
  `scripts/ui/embed_icons.py`).
- Aurebesh AF Canon font by AurekFonts, CC-0.

## License

[MIT](LICENSE) © 2026 Sympath.
