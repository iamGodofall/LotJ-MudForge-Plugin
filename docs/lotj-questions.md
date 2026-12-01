# Questions for Legends of the Jedi

Things we need to know about the game to build LOTJ Companion correctly.
Nothing is broken; we just can't tell from the help files or a play session.
Missing or awkward game data (GMCP suggestions) is in
[lotj-feedback.md](lotj-feedback.md). Shared with the LotJ staff from time
to time. New items go at the end, with the date.

---

### 1. May a client send read-only status commands on its own? (2026-12-01)
- **Why:** the plugin shows only the buttons a character can use right now. When it doesn't know a fact yet (what the character holds, its position, its ship), it would send `score`, `inventory` or `equipment` once at login and hide the answer from the screen.
- **Question:** is that allowed under the rules on automation and botting? If so, how often (once per login, or again after a change)? Until we hear back, the plugin sends them only at login and when the player types `lotj-refresh`.

### 2. Is there a command that lists a character's learned skills in a stable format? (2026-12-01)
- **Why:** actions that need an unlearned skill (crafting, piloting classes, Force powers) should be hidden.
- **Question:** which output is safe to parse (`slist`, `practice`, `skills`)? Is a `Char.Skills` GMCP package planned?

### 3. Which commands report the ship you are aboard, with no side effect? (2026-12-01)
- **Why:** after a reconnect or a plugin reload, no `Ship.Info` arrives until something changes, so the helm can't tell whether you are docked, in space or at the controls.
- **Question:** is there a command (e.g. `status` or `shipstat` at the helm) whose output is meant for reading, or can `Ship.Info` be re-sent on request (`Core.Supports`/`Ship.Request`)?
