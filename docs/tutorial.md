# Guided tutorial (ONB-01)

A short tutorial for players who have never played a MUD. It opens by itself
the first time the plugin loads in a world, and again on later loads until the
player finishes or skips it.

## Source

The flow follows the upstream `LotJ/lotj-mudlet-ui` tutorial
(`src/scripts/setup/tutorial.lua`): a welcome step, Previous and Next, a way
to end it at any step, a farewell, a saved "ran" flag and a command to run it
again. The upstream steps tour the Mudlet UI. Ours teach the game basics and
point at this plugin's windows. The text is our own, not the game's help.

## Steps

| # | Step | Buttons |
| --- | --- | --- |
| 1 | Welcome: what a MUD is | — |
| 2 | Look around | LOOK and EXITS send `look` and `exits` |
| 3 | Move | DIRECTION prefills `north`; opens HELP NORTH in the Holocron |
| 4 | Your character | SCORE, INVENTORY, EQUIPMENT send them |
| 5 | Talk | SAY and NEWBIECHAT prefill `say ` and `newbiechat ` |
| 6 | Ask for help | HELP prefills `help `; opens the Holocron on NEWBIE |
| 7 | Plugin windows | open the station console, the Datapad and the Holocron |
| 8 | Farewell | opens the Holocron on RULES |

Every command a button sends or prefills is a syntax line of the game's help
in `docs/reference/lotj-commands.json`; `tests/acceptance/onb_01_spec.lua`
checks this. "Prefill" puts the text in the command line with `focusPrompt`,
so the player finishes and sends it. A button that was used is ticked (✓).

## Skip and resume

| Action | Effect |
| --- | --- |
| PULAR TUTORIAL | hides it and saves `skipped`; it no longer opens by itself |
| CONCLUIR (last step) | hides it and saves `done` |
| OFF | only closes the window; it opens again at the same step on the next load |
| `lotj-tutorial` | opens it at the saved step |
| `lotj-tutorial restart` | opens it at the welcome step |

Progress is saved per world with `saveTable("lotj-tutorial", { step, status,
tried })` after every change. `status` is `new`, `active`, `skipped` or
`done`; `tried` lists the buttons already used.

## Modules

- `src/domain/tutorial.lua`: steps and pure transitions.
- `src/application/tutorial.lua`: use case with load/save, send, prefill,
  Holocron, open-window and show/hide ports.
- `src/adapters/ui/lotj-tutorial.lua`: the kit window.

## Still to check in MudForge

The window opens on the first load in a world, the buttons work, OFF and
SKIP behave as above, and progress survives a reload.
