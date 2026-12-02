# Suggestions for Legends of the Jedi: GMCP and mapping

A growing list of changes on the LotJ server that would let clients
(MudForge, Mudlet and others) show more and parse less. Each item says what
the game sends today (captured from a real session), why it matters, and what
to send. The list is meant to be shared with the LotJ staff from time to time.
New items go at the end of their section, with the date. Questions about
rules and game behaviour are in [lotj-questions.md](lotj-questions.md).

All examples are GMCP (telnet option 201). Field names follow the conventions
MudForge and Mudlet already read, so one change helps every client.

---

## 1. `Room.Info`: the room on every arrival

### What LotJ sends today (2026-11-30)

```
Room.Info {"vnum": 400, "name": "Welcome to Legends of the Jedi!", "planet": "Ring of Kafrene", "exits": {"north": 0}}
Room.Info {"vnum": 561, "name": "The Cockpit | Academy Transport Shuttle", "planet": "Ring of Kafrene", "exits": {"south": 0}}
```

Seen again on 2026-12-02 (web client; the plugin's `lotj-debug gmcp` prints the last packet per package):

```
Room.Info ×4 @03:14:29: {exits={south="O"} name="A Simple Hotel Room | Ring of Kafrene" planet="Ring of Kafrene" vnum=609}
```

The exit value is now the letter `"O"`, not `0`. We don't know what it means (open?). Either way it is not the room the exit leads to.

### 1.1 Send the destination room number in `exits`
- **Today:** every exit is `0`, so the client knows a direction exists but not where it leads.
- **Why:** with real numbers, the map joins each room to its neighbours however the player got there (flee, portal, taxi), and routes (speedwalk, `findPath`) work. With `0`, the map can only guess from the direction the player walked; anything else starts a new, separate piece of map.
- **Send:** `"exits": {"n": 561, "e": 402}`. Use `-1` for a closed door with nothing known behind it, and pair the exits both ways (A east to B, B west to A).

### 1.2 Split the area out of the name
- **Today:** `"name": "The Cockpit | Academy Transport Shuttle"`; the area is glued to the name with ` | `.
- **Why:** clients show the area as a banner and group rooms by it. They have to cut the string today.
- **Send:** `"name": "The Cockpit", "area": "Academy Transport Shuttle"`. Keep `planet` too; it is useful on its own.

### 1.3 Add `terrain` (the room's sector)
- **Why:** MudForge draws each room by terrain (city, forest, desert, inside, space...), lights it and plays sounds by it. Without it, every room is drawn as an indoor room.
- **Send:** `"terrain": "city"`, using the sector names LotJ already has. The client also accepts `environment`. See §3.3 for mapping LotJ's own sector names.

### 1.4 Amenities as fields, not only `[Hotel]` in the name line
- **Today:** the room name line in the text ends with tags such as `[HOTEL]` (HELP 8 lists HOTEL, Bacta, LIBRARY, WORKSHOP, LOCKER and BANK), and `Room.Info.name` has none. Clients parse the tags out of the text. The plugin reads them from the name line to show QUIT only in a hotel, BANK at a bank, and so on (`flags()` in `src/domain/room.lua`). After a reload it knows nothing until the next `look`.
- **Send:** `"amenities": ["hotel", "bank", "bacta"]` (or `"flags"`). MudForge can then draw the building as an inn or bank (§3.5), and plugins can mark them without parsing text.

### 1.5 Ship context
- **Send:** `"ship": "Destiny"` and `"shipVnum": 123` when the room is inside a ship, and `"space": true` while the ship is in space. Clients would then know they are aboard without parsing "You enter the ship" lines.

### 1.6 Room description and contents (optional)
- **Send:** `"desc": "You stand in the cockpit..."` and a contents list:
  `Room.Players [{"name": "Kyle Katarn"}]`, `Room.Items [...]`, `Room.Mobs [...]` (Mudlet's `Room.*` convention).
- **Why:** a room panel could show the description and a clickable list of who and what is here, instead of re-parsing every `look`.

---

## 2. Other packages

### 2.1 `Char.Base` when the character enters the game
- **Send:** `Char.Base {"name": "Testchar", "race": "Hutt", "class": "...", "level": 1}` at login and after a reconnect.
- **Why:** clients use it to key saved data (comlinks, settings) by character. It is also what triggers MudForge's RPG map to ask for the view (§3.2).

### 2.2 Who has us targeted (space combat)
- **Today:** no message says that another ship has locked onto ours, so clients can't warn the pilot. Our "enemy lock" feature is blocked on this.
- **Send:** `Ship.Threats [{"name": "TIE-123", "locked": true, "distance": 1200}]`, or an event when a lock starts and ends.

### 2.3 Prompt marker
- **Send:** telnet GA or EOR after each prompt, so clients can tell a prompt from a partial line without waiting.

### 2.4 Publish a world map file
- **Today:** the community starter map (`starter-map.dat` in `LotJ/lotj-mudlet-ui`) covers 173 rooms, and its vnums may not match the new timeline (the start room is #400).
- **Send:** an official map export (rooms, exits, areas, terrain) refreshed from the area files, as JSON or a Mudlet `.dat` at a stable URL. MudForge can import either from a URL.

---

### 2.5 The clan in `Char.Info` (2026-12-02)
- **Today:** `Char.Info` has no clan:

```
Char.Info ×12 @02:52:32: {alignment=0 botting=false bottingCooldown=-1 bottingTime=498 combatLevel=1 engineeringLevel=1
  espionageLevel=1 forceLevel=0 huntingLevel=1 leadershipLevel=1 mainClass="Combat" medicLevel=1 name="Testchar"
  pilotingLevel=1 race="Hutt" scienceLevel=1 slicerLevel=1 smugglingLevel=1 topLevel=1}
```

  This character has no clan, so a clanned one may differ; MSDP lists `CLAN`.
- **Why:** the plugin offers each clan the console theme its lore resembles (Republic, Jedi, Separatist, Hutt...) and could colour the UI with the clan's own colours.
- **Send:** `"clan": "The Jedi Order"` and `"clanColor": ["#512714", "#884222"]` (the gradient `clans` already draws).

### 2.6 `Ship.Info` when you board, leave, launch or land (2026-12-02)
- **Today:** boarding a Z-95 loaner ("You enter Z-95 Headhunter 'Loaner 3'.") and `leave` ("You exit the ship.") sent no `Ship.Info`, and neither did logging in off-ship. The plugin now reads those text lines to switch between the ground screen and the helm (`src/domain/flight-events.lua`).
- **Send:** a `Ship.Info` at each of those moments, and an empty `Ship.Info {}` when you leave a ship.

### 2.7 What the prompt shows, as GMCP (2026-12-02)
- **Today:** tone (`%D`), time of day (`%W`), ambience (`%J`) and OOC points (`%b`) exist only as prompt tokens (HELP PROMPT_TOKENS). The plugin offers a "deck prompt" with them and parses it (`src/domain/prompt-info.lua`). A player on the default prompt (`Health: 100%  Movement: 100%`) shows none of them.
- **Send:** `Char.Status {"tone": "none", "timeOfDay": "day", "ambience": "average", "oocPoints": 6, "language": "Basic"}` on change. MSDP already has `OOCLIMIT`.

## 3. MudForge's graphical RPG map (`MudForge.Map`)

MudForge has a **Graphical RPG mode** that draws the map as a pixel-art world, with creatures, players, doors, time of day and weather. It needs only `Room.Info` (§1) plus one small opt-in package. The full spec is the "Protocol Support" page of the MudForge docs (mudforge.org, Docs → Protocol Support → MudForge.Map). Summary:

### 3.1 Opt-in handshake
- The client sends `MudForge.Map.Range {"x": 9, "y": 6}` when the map opens (and on zoom or resize). `{"x": 0, "y": 0}` means stop.
- Send nothing from this package until a Range arrives. A server that ignores the package still gets a working map from `Room.Info`.

### 3.2 Answer every Range with `Env` and `View`
```
MudForge.Map.Env  {"hour": 14, "sun": 2, "sky": 0, "wind": 1}
MudForge.Map.View {"range": [9, 6], "ents": [[501, 1002, 1, 3, "a stray dog"], [77, 1001, 32, 20, "Kyle Katarn", "human/jedi"]]}
```
- `Env` comes from LotJ's planet time and weather (hour 0–23, sun, sky, wind).
- `View` lists everyone in range as `[id, room, flags, level, name, figure]`:
  - `id` must stay unique while the character or mob exists (a counter, never the vnum);
  - `room` is the `Room.Info` number;
  - `figure` is e.g. `"human/jedi"`, `"droid"`, `"wookiee"`.
- Send a View even when nobody is in range (an empty `ents`).

### 3.3 Map LotJ's terrain names once: `MudForge.Map.Terrains`
```
MudForge.Map.Terrains {"inside": "inside", "city": "city", "spaceport": "city", "jungle": "forest", "desert": "desert", "space": "air"}
```
Send it with every answer to a Range, so each LotJ sector is drawn with the right tileset.

### 3.4 Changes as they happen: `MudForge.Map.Update`
```
MudForge.Map.Update {"move": [[77, 1002, 1]], "add": [[901, 1003, 0, 12, "a stormtrooper", "stormtrooper"]], "del": [501]}
```
Include `doors` (`[room, bits]` for open/closed/locked) and `kinds` (`[room, "inn"|"bank"|"shop"|...]`, which can come from the amenities in §1.4).

### 3.5 What players get
- Rooms laid out and joined correctly (needs §1.1).
- Area banners (§1.2).
- Terrain art, light and sounds (§1.3, §3.3).
- Buildings drawn as hotels, banks and cantinas (§1.4, §3.4).
- Other players and mobs walking around the map, with bosses marked.
- Doors that can be opened by clicking them.
- Day, night and weather.

---

## 4. Already good

- `Ship.Info` (hull, shield, energy, speed, piloting, position) and `Ship.System`, `Galaxy.Systems`, `Char.Vitals`, `Char.Enemy`, `Char.Chat` and `Char.Info` already give clients a lot. Thank you.
