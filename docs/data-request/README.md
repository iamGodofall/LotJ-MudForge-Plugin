# Game data for LOTJ Companion: a request to the LotJ staff

Hi! We make **LOTJ Companion**, a free plugin for the MudForge client that
puts Legends of the Jedi on a Star Wars console: ship HUD and radar, galaxy
map, room card, combat feed, comms tabs, and keys for every action. Its goal
is simple: a newcomer who has never typed a MUD command can start playing
LotJ in minutes, and then learn the commands at their own pace. Everything
still happens through the game's own commands; the plugin only reads what
the game shows and suggests what to type.

The next step is to **draw** the game, not only describe it: a character
shown wearing their actual equipment, a fight screen with both sides, a
ship's silhouette on the radar, rooms as tiles on a map. We want to do that
by hand and with care, with no AI-generated images, and stay true to what
LotJ already is. For that we need to know what exists in the game, and how it
looks.

## What we're asking for

One of these, whichever is easiest for you:

1. **Fill in the sheet** in this folder (one CSV file per kind of thing,
   opens in any spreadsheet app or Google Sheets). Every column is optional:
   leave blank anything you'd rather keep secret, and add a `public = no`
   to any row players shouldn't see.
2. **Or run a one-time export** (recommended, see below) and send us the
   files. We'll do the conversion on our side.

Sheets, with the columns we'd use (details in [schema.md](schema.md)):

| File | What it lists |
|---|---|
| [items.csv](items.csv) | Objects: weapons, armour, clothes, tools, food, datapads... |
| [wear_locations.csv](wear_locations.csv) | Wear slots, in drawing order for a paper doll |
| [ships.csv](ships.csv) | Ship models (not player ships): class, stats, silhouette |
| [ship_components.csv](ship_components.csv) | Engines, shields, weapons, hyperdrives and other modules |
| [areas.csv](areas.csv) | Areas: planet, vnum range, theme |
| [rooms.csv](rooms.csv) | Rooms: sector, flags, exits, map coordinates, services |
| [planets.csv](planets.csv) | Planets: system, terrain, controlling clan, hail spots |
| [systems.csv](systems.csv) | Star systems and their galaxy coordinates |
| [mobs.csv](mobs.csv) | NPCs: race, level, role (shop, trainer, guard), worn items |
| [skills.csv](skills.csv) | Skills and Force powers per class, with their command |
| [races.csv](races.csv) | Playable races: looks, size, colours, language |
| [clans.csv](clans.csv) | Clans and factions: colours, emblem, home |
| [crafting.csv](crafting.csv) | What can be crafted, with which skill and parts |
| [slicing.csv](slicing.csv) | Slicing / hacking devices and targets |

The last columns of most sheets are just for art: `icon_hint` (a few words:
"heavy blaster pistol"), `color_primary` / `color_secondary` and
`silhouette_hint`. Even a partial sheet (say, only weapons and ship models)
already lets us draw a lot.

## How to export with little or no load on the server

We'd like the server to stay in control and never have a client crawl lists
or spam commands. Ranked from what we'd recommend most:

1. **A one-time offline export (recommended).** A small script, run by
   staff on a copy of the data files (areas, ships, planets, systems, clans,
   skills), writes them to JSON or CSV. It runs off the game process, so the
   live server does no work at all. You choose what goes in (only `public`
   rows, no quest secrets, no imm-only items) and re-run it when something
   big changes. We're happy to write the script for you if you can share the
   file format, or to start from a sample of one area file.
2. **Published as a versioned static file.** Put the export somewhere
   static (the LotJ website, a GitHub release) as `lotj-data-<version>.json`.
   The plugin downloads it at most once per version over HTTPS and caches
   it, so the game server sees nothing and the web server sees one small
   request per player per update.
3. **GMCP on demand, for what the character sees** (complement, later). For
   what an export can't hold (an item's condition, a crafted item's stats),
   a small packet sent only when the character looks at or picks up the
   thing, e.g. `LotJ.Item.Info { vnum, name, type, wear, condition }`, and
   `Char.Items` / `Char.Equipment` on change (as in our requests doc). Each
   packet is tiny and only reveals what the player could already learn.

What we will **not** do: crawl the world, script `look`/`list`/`identify`
across rooms, or ask for full lists over GMCP. If some data must stay hidden
from players, leaving it out of the export is enough: the plugin simply
won't draw what it doesn't know.

## Optional: player reports of unknown things

To spot what's missing from the data, the plugin can list items and ship
models a player sees that aren't in its database yet. This is **off unless
the player says yes** (asked once, in Portuguese and English, revocable at
any time). It records only an item's name and keywords, a ship's model, and
the room number where it was seen. It never records other players' names,
tells, room descriptions, custom ship names, the account email or anything
the player types. Nothing is sent automatically: the player clicks a link
that opens a pre-filled GitHub issue on our public repository, reads it and
presses *Submit* themselves. No server of ours is involved.

## Contact

Questions about any column, or about what's fine to share, are very
welcome; we'd rather leave something out than use it in a way you don't
like. Related: our [requests](../lotj-admin-requests.md) and
[questions](../lotj-questions.md) for the staff.

Thank you for LotJ, and for reading this far!
