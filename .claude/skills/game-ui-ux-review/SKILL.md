---
name: game-ui-ux-review
description: Use when reviewing or decluttering a dense game or console UI (deck, cockpit, HUD, key grids), deciding which keys stay visible and which move into right-click / long-press context menus, or when asked to "review the UX as a veteran designer" before changing controls.
metadata:
  provenance: self-improving-skills

---
# Game UI UX review

## Overview

A dense console earns its keys: every always-visible key costs attention,
and every key moved into a menu costs discoverability. A review decides
each control on evidence, keeps every action reachable by mouse, touch and
keyboard, and offers only commands the game really has.

**Core principle:** decide per control, from what the control does today,
how often it is used and what object it acts on, and change nothing you
cannot ground.

## The review is a table, then two lists

Write the review as exactly these parts, in order:

1. **Decision table**, one row per existing control:

   | Control | Used (how often, source) | Acts on | Decision | Paths after the change |
   |---|---|---|---|---|

   - *Used*: constant / situational / rare, plus where that comes from
     (game docs, player guide, telemetry, or "assumption").
   - *Acts on*: the object the command needs (a person, a contact, an
     exit), or "none".
   - *Decision* is one of: **key** (stays visible), **object menu** (on the
     thing it names), **overflow menu** (one ▾ key for rare commands with no
     object), **own screen** (it shows information), **merge** (into
     another key, the same command), **drop** (only when another path does
     the very same command).
   - *Paths after the change*: mouse, touch and keyboard, each spelled out
     (click, long-press, ContextMenu key / Shift+F10, Enter).
2. **Changes made now**: the rows that the current task implements.
3. **Proposals**: everything else, each with the area or owner it belongs
   to. A new feature, a new data source or a redesign of another area goes
   here, never in "changes made now".

## Checks before a row can say "object menu", "merge" or "drop"

- **The command exists with that object.** Look it up in the game's
  command reference or help syntax (for example `hail <ship> <message>`)
  before offering it on that object. A verb that takes coordinates or a
  system is not a contact action. When the syntax is not found, the row
  stays as it is and the item becomes a proposal.
- **Three input paths survive.** A control whose only remaining path is a
  gesture (pinch, drag, hover) keeps a key or menu item. Every menu opens
  on right-click, on a long-press (about 500 ms; a move cancels it) and on
  the ContextMenu key or Shift+F10 at the focused element.
- **It stays discoverable.** A row with a menu shows a mark (☰, ▸ or ▾) or
  already opens the menu on click. An overflow menu is a visible key.
- **The frequent case gets no slower.** Constant actions (move, look,
  talk, fight, fly) keep a one-click path.
- **Information gets a screen.** A command whose answer is information
  (lists, status, a description) opens its own window or panel, so the
  answer does not stay only in the scrolling log.

## Quick reference

| Situation | Decision |
|---|---|
| Constant action, no object | key |
| Action that names a person, item, exit or contact | object menu on that thing |
| Rare action, no object (save, quit, bank) | overflow ▾ key |
| Key that duplicates a menu item, same command and argument | drop the key |
| Key whose command is not valid on the object | keep as is, write a proposal |
| Answer is information | own screen |

## Common mistakes

- Offering a menu item the game does not accept on that object ("course to
  <contact>" when COURSE takes coordinates).
- Removing zoom or turn keys because a gesture exists: keyboard users lose
  them.
- Menus reachable by mouse only.
- Inventing indicators, timers or data the system does not send.
- Redesigning areas outside the task inside "changes made now".
- Deciding frequency without saying where it comes from.
