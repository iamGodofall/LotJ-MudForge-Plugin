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

1. **Datapad device** (`src/adapters/ui/lotj-datapad.lua`). The sections and
   their actions are defined in the domain (`sections` in
   `src/domain/datapad.lua`), and the widget draws one tab and one panel per
   section. PREV/NEXT and the SLOT field pick a slot from 1 to 999. DELETE and
   EJECT ask for a second press. DOCK and OFF hide the window; `lotj-datapad`
   or ABRIR DATAPAD on the console opens it again.
2. **Holocron** (`src/adapters/ui/lotj-holocron.lua`, ONB-03). `lotj-holocron
   [topic]` opens it. Three columns: categories, the topics of the open
   category, and the open topic with its see-also links. HELP NO JOGO sends
   `help <word>`; PÁGINA OFICIAL prints a clickable link in the terminal
   (`hyperlink`, which opens http/https URLs in the browser) to the topic's
   official page.
3. **Character info.** The FICHA station shows the character's name and
   vitals (UI-04 live readouts).

### Holocron categories

`scripts/ui/build_holocron.py` writes `src/domain/holocron-catalog.lua`
(CI checks it is current). Every one of the 1000 topics is in exactly one
category:

- a command or passive skill goes to its station console from
  `docs/ui/command-ui.json` (PILOTO, NAVEGAÇÃO, ... SISTEMA), in the console's
  group order;
- every other topic is a guide (GUIAS), grouped by its first
  `inferred_tags` entry (NAVES, COMBATE, FORÇA, ECONOMIA, COMUNICAÇÃO), or
  GERAL. These tags are search aids guessed from the help text, not game facts.

Each topic keeps only its name, the word for `help <word>`, the official URL
and its see-also links, resolved to other topics by keyword or name.

## Data origin

| Piece | Source | In the repo |
| --- | --- | --- |
| Datapad keys | HELP DATAMEM and HELP DATASTAT syntax lines | `docs/reference/lotj-commands.json`; `tests/acceptance/data_01_spec.lua` checks every key against them |
| Holocron topics | Public LotJ help index: topic, keywords, see-also, URL | `docs/reference/lotj-commands.json` (metadata only, no help text) → `src/domain/holocron-catalog.lua` |
| Holocron categories | Console stations; inferred tags for guides | `docs/ui/command-ui.json`, `docs/reference/lotj-commands.json` |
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
- `lua tests/run.lua holocron` and `onb_03`, `node tests/holocron_widget.js`,
  `python tests/test_build_holocron.py`.
- DEV scenarios `datapad` and `holocron`.

Still to check in MudForge: the windows open, tabs and categories switch, each
key's reply appears in the main window, and the Holocron's terminal link opens
the official page.
