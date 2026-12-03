# Data request: sheet columns and export format

The columns of each sheet in this folder, and the JSON the plugin reads.
The request itself is in [README.md](README.md).

## Conventions

- One row per thing. Every column is optional: blank means "unknown" or
  "not shared". `?` in the example rows marks a value only staff know.
- Lists inside a cell are separated by commas (`shop,bank`). Pairs use `:`
  and are separated by `;` (`north:1201;up:1250`).
- `public`: `yes` (players may see it in the plugin), `no` (keep it out; the
  plugin won't draw it). Blank counts as `no`.
- Colours: `#rrggbb` or a plain name (`dull green`). Art columns
  (`icon_hint`, `silhouette_hint`, `color_*`, `tile_hint`) are free text for
  the artist: a few words are enough.
- Text is as players see it in game, with colour codes removed.
- The last row of every sheet is an example: replace or delete it.

### items.csv

| Column | Meaning |
|---|---|
| `vnum` | Object vnum |
| `name` | Short description, as in the inventory ("a DL-44 heavy blaster pistol") |
| `keywords` | Keywords the game accepts, space separated |
| `item_type` | weapon, armor, clothing, container, food, drink, light, datapad, tool, component, ammo, key, comlink, credits... |
| `wear_locations` | Slots it can be worn or held in (see wear_locations.csv) |
| `level` | Level needed to use it, if any |
| `weight` | Weight as the game counts it |
| `cost` | Base price in credits |
| `look_description` | What `look <item>` shows |
| `room_description` | The line shown when it lies in a room |
| `extra_flags` | Flags players can notice (glow, hum, contraband, two-handed...) |
| `weapon_type` | blaster, vibroblade, lightsaber, bowcaster, force pike, disruptor... |
| `damage_min` | Lowest damage, for weapons |
| `damage_max` | Highest damage, for weapons |
| `ammo_type` | What it reloads with |
| `armor` | Armour value, for armour |
| `affects` | Applies such as `hitroll +1,dex +1` |
| `values` | Anything else from v0..v5 worth knowing, as `name=value` pairs |
| `size` | tiny, small, medium, large: how big to draw it |
| `area` | Where it loads (area name) |
| `public` | yes / no |
| `icon_hint` | A few words for the icon ("heavy blaster pistol") |
| `color_primary` | Main colour |
| `color_secondary` | Accent colour |
| `material` | metal, cloth, leather, plastoid, durasteel, organic... |
| `silhouette_hint` | Shape notes for the paper doll ("long barrel, top scope") |
| `notes` | Anything else |

### wear_locations.csv

| Column | Meaning |
|---|---|
| `slot` | The slot's internal name (head, body, about, wield, hold...) |
| `equipment_label` | How `equipment` shows it ("<worn on head>") |
| `draw_layer` | Drawing order for a paper doll: lower is drawn first (skin 0, body 30, about 60...) |
| `body_anchor` | Where it sits on the figure: head, face, ears, neck, torso, back, arms, wrists, hands, waist, legs, feet, left hand, right hand, floating |
| `item_types` | Item types that go there |
| `max_items` | How many at once (2 for wrists, fingers) |
| `notes` | Anything else |

### ships.csv

Ship **models** only, never player-owned ships or their names.

| Column | Meaning |
|---|---|
| `model` | Model name ("Z-95 Headhunter") |
| `ship_class` | fighter, midship, capital, freighter, shuttle, transport, space station... |
| `manufacturer` | Maker, if the game names one |
| `description` | What players read about it |
| `crew_min` | Crew needed to fly it |
| `max_passengers` | Passengers it carries |
| `hull` | Hull points |
| `shields` | Shield points |
| `energy` | Energy |
| `speed` | Real-space speed |
| `hyperspeed` | Hyperdrive class |
| `manuever` | Manoeuvrability (the game's own spelling) |
| `lasers` | Laser cannons |
| `ion_cannons` | Ion cannons |
| `missiles` | Missiles |
| `torpedoes` | Torpedoes |
| `rockets` | Rockets |
| `chaff` | Chaff |
| `cargo` | Cargo capacity |
| `hangar` | yes / no, or its capacity |
| `rooms` | Number of rooms inside (cockpit, gunner seats, cargo hold...) |
| `length_m` | Length in metres, for drawing to scale |
| `public` | yes / no |
| `icon_hint` | A few words for the radar icon |
| `silhouette_hint` | Shape notes ("twin wings, cockpit forward") |
| `color_primary` | Main hull colour |
| `color_secondary` | Markings colour |
| `notes` | Anything else |

### ship_components.csv

| Column | Meaning |
|---|---|
| `vnum` | Object vnum, if it is an object |
| `name` | Name as players see it |
| `keywords` | Keywords |
| `component_type` | engine, shield generator, hyperdrive, laser, ion cannon, launcher, sensor, armour plating, cargo module... |
| `ship_classes` | Classes it fits |
| `stat` | Which ship stat it changes |
| `stat_change` | By how much (`+1`, `+50`) |
| `crafting_skill` | Skill that makes or installs it |
| `public` | yes / no |
| `icon_hint` | A few words for the icon |
| `color_primary` | Main colour |
| `notes` | Anything else |

### areas.csv

| Column | Meaning |
|---|---|
| `area_file` | File name |
| `name` | Area name |
| `planet` | Planet it is on (blank for ships or space) |
| `vnum_low` | First room vnum |
| `vnum_high` | Last room vnum |
| `level_low` | Suggested lowest level |
| `level_high` | Suggested highest level |
| `theme` | city, spaceport, cantina, jungle, desert, swamp, ice, forest, mountains, underground, station, ship, ruins... |
| `climate` | temperate, arid, frozen, humid... |
| `public` | yes / no |
| `tileset_hint` | Look of the floor and walls ("durasteel plating, red lights") |
| `ambient_color` | The area's general colour |
| `notes` | Anything else |

### rooms.csv

Only public rooms. Player homes and other player-written rooms stay out.

| Column | Meaning |
|---|---|
| `vnum` | Room vnum |
| `name` | Room name |
| `area` | Area name |
| `planet` | Planet |
| `sector` | inside, city, field, forest, hills, mountain, water, underwater, air, desert, swamp... |
| `room_flags` | Flags players can notice (safe, hotel, bacta, can't recall, dark, indoors, spacecraft, can land...) |
| `exits` | `direction:vnum` pairs |
| `x` | Map coordinate, if the area has one |
| `y` | Map coordinate |
| `z` | Map coordinate (floor) |
| `services` | shop, bank, trainer, workshop, hotel, garage, shipyard, hospital, clan hall... |
| `hail_spot` | yes when a taxi or shuttle can be hailed here |
| `dark` | yes when it is dark without a light |
| `public` | yes / no |
| `tile_hint` | Look of the room for a tile ("busy street, shop fronts") |
| `notes` | Anything else |

### planets.csv

| Column | Meaning |
|---|---|
| `name` | Planet name |
| `system` | Star system |
| `x` | Galaxy / space coordinate |
| `y` | Galaxy / space coordinate |
| `z` | Galaxy / space coordinate |
| `terrain` | Main terrains |
| `climate` | Climate |
| `governed_by` | Controlling clan, if public |
| `population` | none, low, medium, high |
| `hail_spots` | Room vnums where you can hail transport |
| `description` | What players read about it |
| `public` | yes / no |
| `icon_hint` | A few words for the map icon |
| `color_primary` | Main colour seen from space |
| `color_secondary` | Second colour (clouds, ice, land) |
| `rings` | yes / no |
| `moons` | How many moons |
| `notes` | Anything else |

### systems.csv

| Column | Meaning |
|---|---|
| `name` | System name |
| `x` | Galaxy coordinate |
| `y` | Galaxy coordinate |
| `z` | Galaxy coordinate |
| `region` | Core Worlds, Mid Rim, Outer Rim... |
| `star_type` | yellow, red giant, white dwarf, binary... |
| `star_color` | Star colour |
| `planets` | Planets in it |
| `public` | yes / no |
| `notes` | Anything else |

### mobs.csv

| Column | Meaning |
|---|---|
| `vnum` | Mobile vnum |
| `name` | Short description ("a protocol droid") |
| `keywords` | Keywords |
| `race` | Race |
| `sex` | male, female, neutral |
| `level` | Level |
| `role` | shopkeeper, trainer, banker, guard, quest giver, pilot, wildlife, enemy... |
| `act_flags` | Flags players can notice (aggressive, sentinel, wimpy...) |
| `shop_types` | Item types it buys or sells |
| `area` | Area name |
| `worn_items` | Object vnums it wears or wields, for drawing it |
| `room_description` | The line shown in a room |
| `look_description` | What `look <mob>` shows |
| `public` | yes / no |
| `icon_hint` | A few words for the portrait |
| `body_type` | humanoid, droid, quadruped, avian, reptile, insectoid... |
| `color_primary` | Main colour |
| `color_secondary` | Accent colour |
| `notes` | Anything else |

### skills.csv

| Column | Meaning |
|---|---|
| `name` | Skill name |
| `type` | skill, weapon, force power, language, tongue |
| `class` | combat, piloting, engineering, bounty hunting, smuggling, diplomacy, leadership, force |
| `level` | Class level where it can be learned |
| `command_syntax` | How it is typed ("snipe <direction> <target>"); `(passive)` if never typed |
| `targets` | self, character, object, direction, ship, none |
| `position` | Lowest position to use it (standing, fighting, sitting...) |
| `cost` | Move / mana (Force) cost |
| `lag` | Wait after use, in rounds or seconds |
| `bottable` | yes when HELP BOTTING allows automating it |
| `description` | One sentence on what it does |
| `public` | yes / no |
| `icon_hint` | A few words for the skill icon |
| `notes` | Anything else |

### races.csv

| Column | Meaning |
|---|---|
| `name` | Race name |
| `playable` | yes / no |
| `language` | Native language |
| `str` | Strength modifier |
| `dex` | Dexterity modifier |
| `con` | Constitution modifier |
| `int` | Intelligence modifier |
| `wis` | Wisdom modifier |
| `cha` | Charisma modifier |
| `lck` | Luck modifier |
| `frc` | Force modifier |
| `class_bonus` | Classes the race is better at |
| `class_limits` | Classes the race is worse at or can't take |
| `height_range` | Usual height |
| `weight_range` | Usual weight |
| `skin_colors` | Skin, fur or scale colours a character can have |
| `hair_colors` | Hair colours |
| `eye_colors` | Eye colours |
| `body_type` | humanoid, quadruped, avian, reptilian, insectoid... |
| `size` | small, medium, large: how big to draw it |
| `description` | What players read about it |
| `public` | yes / no |
| `icon_hint` | A few words for the portrait |
| `notes` | Anything else |

### clans.csv

Only what players already see in `clans` / `showclan`.

| Column | Meaning |
|---|---|
| `name` | Clan name |
| `type` | major, minor, guild, crime syndicate, corporation... |
| `parent` | Parent clan, for subclans |
| `home_planet` | Home planet |
| `description` | What players read about it |
| `public` | yes / no |
| `color_primary` | Main colour |
| `color_secondary` | Accent colour |
| `emblem_hint` | Shape and symbol for the emblem |
| `notes` | Anything else |

### crafting.csv

| Column | Meaning |
|---|---|
| `product` | What is made ("a blaster pistol") |
| `product_type` | Item type made |
| `skill` | Skill / command that makes it |
| `tools` | Tools that must be held |
| `components` | Parts used, with counts (`battery x1,circuit x1`) |
| `workshop_flag` | Room flag or service needed (factory, workshop...) |
| `result_stats` | How the result's stats are decided |
| `public` | yes / no |
| `icon_hint` | A few words for the icon |
| `notes` | Anything else |

### slicing.csv

| Column | Meaning |
|---|---|
| `device` | Device or item used |
| `keywords` | Keywords |
| `skill` | Skill used |
| `target` | terminal, door, ship, droid, account... |
| `effect` | What a success does |
| `public` | yes / no |
| `icon_hint` | A few words for the icon |
| `notes` | Anything else |

## The JSON the plugin reads

A staff export (or the filled sheet, converted by us) becomes one file,
`lotj-data-<version>.json`, with one list per sheet. Fields keep the column
names; list cells become arrays; numbers stay numbers; rows with
`public = no` are left out before publishing.

```json
{
  "version": "2026-12-03",
  "items": [
    { "vnum": 1201, "name": "a DL-44 heavy blaster pistol",
      "keywords": ["dl-44", "heavy", "blaster", "pistol"], "item_type": "weapon",
      "wear_locations": ["hold"], "weapon_type": "blaster", "damage_min": 4, "damage_max": 18,
      "icon_hint": "heavy blaster pistol", "color_primary": "#2b2b2b", "color_secondary": "#8a8f99",
      "material": "metal", "silhouette_hint": "pistol, long barrel, top scope" }
  ],
  "wear_locations": [], "ships": [], "ship_components": [], "areas": [], "rooms": [],
  "planets": [], "systems": [], "mobs": [], "skills": [], "races": [], "clans": [],
  "crafting": [], "slicing": []
}
```

Lookups in the plugin go by `vnum` when the game gives one (GMCP), else by
`name` as shown on screen (lower case, colour codes removed), else by
`keywords`. The art columns are what the tileset, paper doll and fight
screen draw from; anything missing falls back to a generic icon for its
`item_type` / `ship_class` / `sector`.

## Player reports of unknown things

When the player has said yes (setting `data_reports`), the plugin keeps a
local list of items and ship models it saw and could not find in the JSON
above. `lotj-data send` turns the list into a link to a pre-filled issue on
the plugin's public GitHub repository; the player reads it and submits it.
Each entry is one line:

```
- item | a durasteel toolkit | keys: toolkit durasteel | seen: inventory, room 1201, Corellia
- ship | Z-95 Headhunter | seen: radar, Corellia
```

Kept per entry: `kind` (item, ship), `name`, `keywords`, `source`
(inventory, equipment, radar), `room` (vnum) and `planet`. Never kept:
other players' names, tells, channels, room descriptions, custom ship
names, the account email from `score`, anything typed by the player.
