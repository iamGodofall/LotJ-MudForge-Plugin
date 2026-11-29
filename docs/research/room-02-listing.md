# ROOM-02: how the room listing is parsed

Status: **implemented with a structural rule** (2026-11-29). No source gives a
pattern for the lines that list who and what is in a room, so the plugin reads
them by position, not by wording. Check it in the client.

## Where we looked

| Source | Result |
| --- | --- |
| Upstream `LotJ/lotj-mudlet-ui` triggers and scripts | No trigger for room contents. GMCP `Room.Info` carries `vnum`, `name`, `exits`, `planet`, `x`, `y`, `z` (mapper `onEnterRoom`); no contents. |
| Upstream `LotJCommunity/LOTJ-Mudlet-Scripts` packages | Only `^I see no (.*) here.$` (Autobuildship, Autoflight): a failed look, not a listing. |
| LotJ FAQ, <https://www.legendsofthejedi.com/guides/faq> | Ships and structures "sit in the room description just under the exits". So the order is name, description, exits line, then contents. |
| LotJ guide "The Complete Guide to IC Communications", <https://www.legendsofthejedi.com/guides/ic-communications> | A player's long description reads like "A very strong, good looking tan Human Male is standing here." (or "is sitting here.", or a custom `ACTION` text). |
| HELP A, <https://www.legendsofthejedi.com/help?topic=A> | `CONFIG +AUTOEXIT` shows the exits on entering a room; example prompt `<20hp 10bp 20mv>`. |

## The rule (src/domain/room.lua, src/application/room-panel.lua)

1. The room-name line (the `Room.Info` name, compared without spaces and `&`
   like upstream `checkAmenityLine`, optionally followed by an amenity tag)
   starts the description.
2. The description ends at a blank line, a prompt, a line FND-05 classifies as
   anything but `other`, or the exits line (`Exits…` / `[Exits…`).
3. After the exits line, every line is one entity until a blank line, a prompt
   (`<…NNhp…>`), a classified line, or 30 lines.
4. If `Room.Info` arrives after the text, the last 30 lines are replayed from
   the name line.

Entities stay in the terminal; only the description is removed (ROOM-01).

## Menu

A listing line shows a short description, not the keyword the game wants, so
the plugin cannot build `look <keyword>` itself. Each menu choice prefills the
command line (`focusPrompt("consider ")`) for the player to finish. Commands,
each with its help topic in `docs/reference/lotj-commands.json`:

| Menu | Help topic | Syntax |
| --- | --- | --- |
| look | EXAMINE LOOK | `look <character>`, `look <object>` |
| glance | GLANCE | `glance <victim>` |
| consider | CONSIDER | `consider <character>` |
| follow | FOLLOW GROUP | `follow <character>;` |
| get | DROP GET GIVE PUT TAKE | `get <object>` |
| kill | KILL MURDER | `kill <victim>` |

## What to check in the client

- With `CONFIG +AUTOEXIT`, the lines under `Exits:` are the room's ships,
  objects and characters, and the prompt ends them.
- Without autoexit there is no exits line: contents run into the description
  (up to 30 lines). If that happens, turn autoexit on or set
  `lotj-set room_panel_gag off`.
- The exact exits line wording.
