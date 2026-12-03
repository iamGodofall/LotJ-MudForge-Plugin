# Requests for the LotJ staff

What would let LOTJ Companion put every possible action on the screen, so a
new player can just choose what to do without knowing the commands first.

Two ways to help, for each item:

- **A. Tell us** (staff-only knowledge we write into the plugin once).
- **B. Let GMCP tell the client.** The game sends what the character can
  already see or do right now, and nothing more: no hidden vnums, no stats of
  other players, nothing a player couldn't learn by playing. Then the plugin
  never has to guess, and the game stays in control of what is revealed.

Related: open questions in [lotj-questions.md](lotj-questions.md) and
GMCP data fixes in [lotj-feedback.md](lotj-feedback.md). New items go at the
end, with the date.

---

## 1. Actions available here (2026-12-02)

The most useful one. Today the plugin guesses from the help files, the
`[TAG]`s on the room title and what it has seen on screen.

- **A.** For each command a player can type: what it needs (position, a room
  flag, an item type in hand, a skill, a clan rank, being aboard or piloting)
  and what it costs. A table or the source of the checks is enough.
- **B.** A `Room.Actions` packet on every room change and when it changes:

  ```json
  { "room": ["hail", "save", "quit", "bank", "locker", "research"],
    "entities": [
      { "name": "a protocol droid", "kind": "mob",    "actions": ["look", "greet", "list", "buy"] },
      { "name": "Ruhn",             "kind": "player", "actions": ["look", "greet", "tell", "give", "approach"] },
      { "name": "a datapad",        "kind": "object", "actions": ["look", "get", "study"] }
    ],
    "exits": { "north": ["go", "scan", "peek"], "up": ["go"] } }
  ```

  Only actions this character can use now (skills learned, position right,
  item at hand). Names as the character sees them (dubbed or not), so nothing
  leaks.

## 2. Room facts (2026-12-02)

- **A.** The full list of room flags shown as `[TAG]`s and what each enables.
- **B.** In `Room.Info`: `flags` (`["hotel", "bacta"]`), `ambience`
  (`"loud"`), `terrain` (sector), `dark` (true when you can't see), and
  `timeOfDay` (`"day"`). These are already in the prompt tokens or the room
  title; as fields they need no parsing.

## 3. The character's own state (2026-12-02)

What the score, prompt and status commands show today, as fields:

- **B.** `Char.Status`: `position` (standing/sitting/resting/sleeping),
  `tone`, `language`, `oocPoints`, `afk`, `mentalState`, `weight` / `maxWeight`,
  `flashlight`, `actionTimer`.
- **B.** `Char.Items` (inventory) and `Char.Equipment` (slot, item, keyword,
  condition), sent on change. Today the plugin sends `inventory` and
  `equipment` and hides the answer (see question 1 in lotj-questions.md).
- **B.** `Char.Skills`: learned skills with their percentage and a `bottable`
  flag (HELP BOTTING), sent on change.

## 4. Travel (2026-12-02)

- **A.** The hail locations of each planet, or a rule for which rooms are
  hail spots.
- **B.** `Room.Hail` when standing at a hail spot: the destinations, so the
  HAIL key opens a list to click instead of a text list to read.
- **A/B.** A public map per planet (rooms, exits, coordinates) or permission
  to ship the plugin's own mapper data, so new players see the whole city.

## 5. Ships (2026-12-02)

- **B.** `Ship.Info` whenever you board, leave, launch or land (an empty one
  when you leave), and on request after a reconnect or copyover.
- **B.** `Ship.Contacts` (what `radar` lists), `Ship.Target` (locked target)
  and `Ship.Weapons` (what can fire now), so the helm keys show only what
  works.

## 6. Messages the plugin reads (2026-12-02)

- **A.** The exact lines for: sitting, resting, sleeping, standing and waking
  (and their "already" forms), board / leave / land / launch, combat start and
  end, the bot time limit and its reset, and each bottable skill's success,
  failure and interruption. The plugin matches SMAUG's wording today.
- **B.** Or a `Char.Event` packet with a short code for each (`"position"`,
  `"boarded"`, `"landed"`, `"botLimit"` ...), so a reworded message never breaks
  the client.

## 7. Comms and time (2026-12-02)

- **B.** `Comm.Channel` per message: channel, speaker as seen, text, so chats
  sort into tabs without matching colours or words.
- **B.** `Game.Time`: time of day on this planet, and the server's EST time.

## 8. Rules for clients (2026-12-02)

- **A.** Which automatic, read-only commands a client may send (and how
  often), and whether a client may set the player's `prompt` when the player
  presses a button for it. The plugin only prefills the prompt today; the
  player sends it.

## 9. Game data for graphics (2026-12-03)

To draw the game by hand (a character wearing their real equipment, a fight
screen, ship silhouettes on the radar, rooms as map tiles), the plugin needs
to know what exists and how it looks.

- **A.** Fill in the sheet in [data-request/](data-request/README.md): items,
  wear slots, ship models and components, areas, rooms, planets, systems,
  mobs, skills per class, races, clans, crafting and slicing. Every column is
  optional; rows marked `public = no` stay out of the plugin.
- **A.** Or, better for the server: a one-time offline export of the data
  files to JSON, run by staff off the game process and published as a
  versioned static file the plugin downloads once per version.
- **B.** Later, for what an export can't hold: `LotJ.Item.Info` sent only
  when the character looks at or picks up an item.

Players may also opt in to reporting items and ship models the plugin doesn't
know yet: they click a link to a pre-filled public GitHub issue and submit
it themselves. Nothing private is included and nothing is sent automatically.
