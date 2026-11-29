# Datapad and Holocron: first delivery (DATA-01)

The Datapad and the Holocron show only data the plugin can actually get. A
panel that would need data with no known source is not drawn. This page lists
each piece, where it comes from, and what is still missing.

## Flow

```
lotj-datapad ─┐
              ├─> Datapad device: FILES · INBOX · DISKS · SECURITY · STATUS
ABRIR DATAPAD ┘     every key sends one datamem/datastat line; replies stay in the main window

lotj-console / palette ─> Holocron: help topics by category ─> `help <topic>` or the official page
lotj-console sheet ─────> FICHA station: name and vitals from GMCP
```

1. **Datapad device** (`src/widgets/lotj-datapad.lua`). The sections and
   their actions are defined in the domain (`sections` in
   `src/domain/datapad.lua`), and the widget draws one tab and one panel per
   section. PREV/NEXT and the SLOT field pick a slot from 1 to 999. DELETE and
   EJECT ask for a second press. DOCK and OFF hide the window; `lotj-datapad`
   or ABRIR DATAPAD on the console opens it again.
2. **Holocron** (catalog). Help topics, browsed by category, open with the
   game's `help <topic>` or the official help page (ONB-03).
3. **Character info.** The FICHA station shows the character's name and
   vitals (UI-04 live readouts).

## Data origin

| Piece | Source | In the repo |
| --- | --- | --- |
| Datapad keys | HELP DATAMEM and HELP DATASTAT syntax lines | `docs/reference/lotj-commands.json`; `tests/acceptance/data_01_spec.lua` checks every key against them |
| Holocron topics | Public LotJ help index: topic, keywords, see-also, URL | `docs/reference/lotj-commands.json` (metadata only, no help text) |
| Character name | GMCP `Char.Info.name` | `src/domain/live-readout.lua` |
| Vitals | GMCP `Char.Vitals` (`hp/maxHp`, `move/maxMove`, `mana/maxMana`) | status bar and live readouts |

The help text itself is copyrighted and is never copied into the repo. The
Holocron links to it instead.

## Not shown, and why

- **Slot contents, memory gauge, BIO LOCK and RX lights** (Figma datapad
  frame). They need the output of `datamem view`, `datastat` and
  `datamem receive`, which has not been captured from a live session. Each needs
  a recorded sample and a parser with fixtures first.
- **File body.** The game opens its own editor after `datamem write`.
- **Credits, injuries, skills.** Plain-text replies (`money`, `injurys`,
  `skills`) with no captured format.

## Checked offline

- `lua tests/run.lua data_01`: data origin, tabs and panels, navigation.
- `node tests/datapad_widget.js`: tab switching and key messages in the page.
- DEV scenario `datapad`.

Still to check in MudForge: the window opens, tabs switch, and each key's
reply appears in the main window.
