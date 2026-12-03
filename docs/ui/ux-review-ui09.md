# UI-09 · UX review of the deck's keys and menus

Method: `.claude/skills/game-ui-ux-review/SKILL.md`. Every command checked
against its help syntax in `docs/reference/lotj-commands.json`. Frequency
comes from LotJ play (veteran use) unless the row says otherwise.

Every menu below opens on a right click, a long press (500 ms; a move
cancels it) and the ContextMenu key or Shift+F10 on the focused row or key.
The menus are `mudforge.showMenu`, so they are never clipped by the deck.

## Decision table

| Control | Used (how often, source) | Acts on | Decision | Paths after the change |
|---|---|---|---|---|
| SEARCH | situational (play) | none | key | click · tap · Tab + Enter |
| SCAN ▸ | situational (play) | an exit (`scan <dir>`) | drop: each exit's PEEK sends the same `scan <dir>` | PEEK on the exit row (click · tap · Tab + Enter) |
| REST / WAKE | constant (play) | none | key | click · tap · Tab + Enter |
| FOLLOW ▸ | situational (play) | a person (`follow <character>`) | drop: the HERE row's menu has FOLLOW | HERE row menu (click, right click, long press, ContextMenu / Shift+F10) |
| HAIL | constant on planets (play) | none (opens the HAIL screen) | key | click · tap · Tab + Enter |
| SAVE | rare (play) | none | overflow menu | MORE ▾ (click, right click, long press, ContextMenu / Shift+F10) |
| RESEARCH ▸ | occasional, only in a library (action-requirements: roomFlag library) | a skill | overflow menu | MORE ▾ |
| BANK | occasional, only in a bank (play) | none (`bank list`) | overflow menu | MORE ▾ |
| LOCKER | occasional (play) | none (`locker list`) | overflow menu | MORE ▾ |
| QUIT ▸ | rare, only in a hotel (action-requirements: roomFlag hotel) | none | overflow menu | MORE ▾ |
| HERE row | constant (play) | a person or thing | object menu (was: click and right click only); adds TELL, SAYTO, GIVE (help: `tell <character> <message>`, `sayto <victim> <message>`, `give <object> <character>`) | click · right click · long press · ContextMenu / Shift+F10 · Enter |
| LOOKING AT: SAYTO ▸ · TELL ▸ · GIVE ▸ | constant while looking (play) | the person looked at | key (the name is known, so the command is complete) | click · tap · Tab + Enter |
| LAUNCH ▸ · LAND ▸ | constant at the helm (play) | none | key | click · tap · Tab + Enter |
| FACE (pilot grid) | constant in a fight (play) | a contact (`face <ship>`) | drop: the TARGET box's FACE and the contact menu's FACE send it | TARGET box FACE; CONTACTS row menu |
| COURSE ▸ | constant (play) | coordinates (`course <x> <y> <z>`) | key | click · tap · Tab + Enter |
| AUTOPILOT · AUTOTRACK | constant (play) | none | key | click · tap · Tab + Enter |
| ACONFIG ▸ | rare (play) | none | overflow menu | MORE ▾ at the helm |
| CONTACTS row | constant in space (play) | a contact | object menu: TARGET, FACE, COURSE AWAY (`course away <target>`), HAIL ▸ (`hail <ship> <message>`). A click still targets. | click (target) · right click · long press · ContextMenu / Shift+F10 |
| Canopy right-click | constant in space (play) | a contact or none | unchanged (SHIP-02 owns it) | right click |

## Changes made now

- MORE ▾ key: SAVE, RESEARCH ▸, BANK, LOCKER, QUIT ▸ on the ground and
  ACONFIG ▸ at the helm move into it. It shows only when one of them is
  usable now, so the action requirements still hide what does not apply.
- SCAN ▸, FOLLOW ▸ and the pilot FACE key are dropped; their commands stay
  on PEEK, the HERE menu and the TARGET box / contact menu.
- HERE row menu: TELL, SAYTO and GIVE added; long press and the keyboard
  menu key added.
- CONTACTS row menu: TARGET, FACE, COURSE AWAY, HAIL ▸. FACE and COURSE
  AWAY only at the controls.
- One menu helper (`menuOn`) gives every menu the same three input paths.

## Proposals

- P1 · Object types on HERE (person, object, mob) so GET is offered only on
  things and TELL only on people. Owner: room panel (ROOM-*), needs the
  game to tell the kinds apart.
- P2 · HYPERSPACE and CALCULATE from a systems list, not from contacts
  (CALCULATE takes a system or coordinates). Owner: NAV station.
- P3 · An exit menu (PEEK, OPEN, CLOSE, LOCK) on each exit row. Owner:
  room panel.
- P4 · BANK, LOCKER, RESEARCH and ACONFIG answers in their own screens
  (information gets a screen). Owner: datapad.
- P5 · LAUNCH / LAND variants in a menu on their keys (orbit, hover,
  abort; pad, bay). Owner: helm.
- P6 · The canopy's contact commands (matchvector, dock, board,
  tractorbeam, jam) on the CONTACTS rows too, once contact types are known.
  Owner: SHIP-02 cockpit.
- P7 · Confirm WAKE when sleeping in a dangerous room. Owner: deck.
