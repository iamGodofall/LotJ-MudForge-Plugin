# Compatibility and release regressions (QA-04)

## Versions

| Item | Supported | Checked by |
|---|---|---|
| MudForge NextGen runtime | Lua 5.1 | CI: `luac -p` on Lua 5.1.5 for every file under `src/` and `dev/` |
| Lua 5.4 (forward check) | parses and passes the suite | CI: Lua 5.4.8 syntax and specs |
| Widget JavaScript | ES5 page scripts in HTML widgets | `node tests/*_widget.js`, 100% line floor (`tests/js_coverage.js`) |
| GMCP fields | `Char.Vitals`, `Ship.Info` and the other packages read | `scripts/ci/gmcp/validate.py src` |
| Desktop and mobile layouts | 1440 px desktop, iPhone SE width | `tests/test_mobile_se.py` offline; **client check pending** |
| MudForge phone layout switch | v2.0.6923: phone layout below `innerWidth` 768, desktop from 768 (measured live 2026-12-04). The deck's narrow layout and phone inset switch at the same width (`NARROW` in `src/domain/deck.lua`) | `tests/domain/deck_spec.lua`, `tests/deck_widget_spec.lua` (767 phone, 768 desktop) |

## Release cases

| Case | Expected | Test |
|---|---|---|
| Reconnect (3 cycles) | Ship row and opponent hidden, chat history cleared, nothing sent | `tests/acceptance/qa_04_spec.lua` §1 |
| Hook for another session id | Ignored | `qa_04_spec.lua` §1 |
| 1000 chat lines before the Comms Hub is ready | Replay capped at 250 | `qa_04_spec.lua` §2 |
| 4000 GMCP packets | Last values shown, nothing sent | `qa_04_spec.lua` §2 |
| More than 256 radar contacts | Capped at 256 | `tests/scrapper_cockpit_spec.lua` |
| Comms Hub page history | Each tab keeps at most 250 rows | `tests/comms_hub_widget.js` |
| Broken or old saved tables (`lotj-settings`, `lotj-galaxy-markers`) | Plugin loads with defaults, valid entries kept | `qa_04_spec.lua` §3 |
| Ground map widget fails to create | Plugin keeps loading | `tests/widget_edges_spec.lua` |
| One GMCP listener per package | No duplicates | `tests/scrapper_cockpit_spec.lua` |

## Still to check in the MudForge client

The full client walkthrough for 1.0.0 is [docs/client-checklist.md](client-checklist.md).

- Desktop and mobile layout, focus and keyboard (UI-01).
- Installing over an older version keeps saved settings and markers (REL-01).
