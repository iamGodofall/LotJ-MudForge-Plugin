# Questions for Legends of the Jedi

Things we need to know about the game to build LOTJ Companion correctly.
Nothing is broken; we just can't tell from the help files or a play session.
Missing or awkward game data (GMCP suggestions) is in
[lotj-feedback.md](lotj-feedback.md); what would let the UI show every action is in
[lotj-admin-requests.md](lotj-admin-requests.md). Shared with the LotJ staff from time
to time. New items go at the end, with the date.

---

### 1. May a client send read-only status commands on its own? (2026-12-01)
- **Why:** the plugin shows only the buttons a character can use right now. When it doesn't know a fact yet (what the character holds, its position, its ship), it would send `score`, `inventory` or `equipment` once at login and hide the answer from the screen.
- **What the plugin sends:** at most one of these per 2.5 s, once per login, only for facts a button needs:

```
score        -> "Physical status: You are standing."  (position)
inventory    -> "You are carrying: ..."                (items held)
equipment    -> "<worn on head>  A duraplast combat helmet (superb)"
practice     -> "---Skills ---" rows of "<name>  <n>%"   (learned skills)
```

  The answers are hidden from the screen (`src/application/game-state.lua`). The CHARACTER panel also sends `inventory`, `equipment`, `score` and `who` when the player opens a tab.
- **Question:** is that allowed under the rules on automation and botting? If so, how often (once per login, or again after a change)? Until we hear back, the plugin sends them only at login and when the player types `lotj-refresh`.

### 2. Is there a command that lists a character's learned skills in a stable format? (2026-12-01)
- **Why:** actions that need an unlearned skill (crafting, piloting classes, Force powers) should be hidden.
- **What the plugin does today:** it parses `practice` (recorded live, `tests/fixtures/`): rows of up to three `name  n%` cells under `---Skills---` and `---Weapons---`, then the line "To see a shorter practice list...". SEARCH and SCAN answer "Huh?" for a new character, so their buttons stay hidden until `practice` lists them.
- **Question:** which output is safe to parse (`slist`, `practice`, `skills`)? Is a `Char.Skills` GMCP package planned?

### 3. Which commands report the ship you are aboard, with no side effect? (2026-12-01)
- **Why:** after a reconnect or a plugin reload, no `Ship.Info` arrives until something changes, so the helm can't tell whether you are docked, in space or at the controls.
- **Question:** is there a command (e.g. `status` or `shipstat` at the helm) whose output is meant for reading, or can `Ship.Info` be re-sent on request (`Core.Supports`/`Ship.Request`)?

### 4. Does GMCP stop after a copyover? (2026-12-02)
- **What we saw:** after "Copyover recovery complete." the web client (MudForge 2.0.6923) got no more GMCP: Room.Info and Char.Vitals froze until we reconnected, while text kept coming. Asking again with `Core.Supports.Set ["Char 1", "Room 1", "Ship 1"]` did not bring it back. The plugin now prints a note in the log after a copyover: reconnect if the map stops updating.
- **Question:** does the server keep GMCP after a copyover, or must the client negotiate again (and how: `Core.Hello`, the telnet option)?

### 5. Is Ship.Info sent when you board or leave a ship? (2026-12-02)
- **What we saw:** boarding a Z-95 loaner and `leave` sent no Ship.Info; a login while not aboard sent none either. Rooms inside a ship have no `planet` in Room.Info, so the plugin now treats a room with a planet as "off the ship".
- **What the plugin does now:** it reads the lines "You enter <ship> '<name>'.", "Landing sequence complete." and "You exit the ship." instead. Rooms inside a ship can have a `planet` too (the cockpit had `planet="Ring of Kafrene"`), so "no planet" was not a reliable sign.
- **Question:** is an empty Ship.Info (or another signal) planned when you leave a ship?

### 6. What do `bottingTime` and `bottingCooldown` mean? (2026-12-02)
- **What we saw:** `Char.Info` has `botting=false bottingCooldown=-1 bottingTime=498`. HELP BOTTING describes a time limit ("Botting time limit reached.") and a reset ("You may now bot again.").
- **Question:** is `bottingTime` the seconds botted in the current window, and `bottingCooldown` the seconds left before you may bot again (-1 when none)? The AUTO panel could then show the time left instead of waiting for the text.

### 7. What does the exit value `"O"` in `Room.Info` mean? (2026-12-02)
- **What we saw:** `exits={south="O"}` in the hotel room (vnum 609); earlier rooms sent `0`.
- **Question:** is `"O"` a door state (open)? Could the exits carry the destination room number (see lotj-feedback.md 1.1)?
