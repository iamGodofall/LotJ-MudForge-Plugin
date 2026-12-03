# Star Wars map tileset (MAP-05)

A first set of Star Wars ground tiles for MudForge's **Graphical RPG mode**,
in the same format and grid as MudForge's own tilesets.

- Files: `assets/map-art/lotj/pack.json`, `tiles.png`, `preview.html`.
- Generator: `python scripts/map/sw_tileset.py` (`--check` fails when the files are out of date).
- Test: `python tests/test_sw_tileset.py` (CI: "Draft Combat and Log Regex Fixtures" workflow).
- Preview: open `assets/map-art/lotj/preview.html` in a browser. It shows every tile by name, a sample
  street, and the whole sheet.

## The base: MudForge's built-in tilesets

Checked on 2026-12-03 against the web client (play.mudvault.org) and the docs
(mudforge.org, Docs → Protocol Support → MudForge.Map; mudforge.org/rpg-mapper).

- Graphical RPG mode has three tilesets: **Emberfall**, **Greenwood** and **Gravemoor**. The client loads
  each from `/map-art/<id>/pack.json` (`ember`, `green`, `grave`) and `/map-art/common/` for the figures.
- `pack.json` holds `format` 1, `id`, `name`, `tiles` (`image`, `columns` 32, `count`), `sprites` (a
  second sheet for trees, details, doors, fringes, furniture and roofs), `fallback` (`"notset"`), `roof`,
  `path`, `mat`, `terrains` and `furniture`.
- `tiles.png` is a sheet of **16 x 16** ground tiles, **32 columns** (Emberfall: 512 x 112, 193 tiles).
- Each terrain has `floor: [first, count]` (3 variants), `liquid`, `light` (`ambient`, `wall`, `glow`)
  and, for roofed or walled terrains, `top` and `front: [first, count]` (2 each): the cap and the face of
  the walls. Open terrains add `objects`, `details`, `plain` and `fringe` from the sprite sheet.
- The 45 terrain names: air, beach, building, catacomb, cave, city, cloud, crystal, darkforest, desert,
  dunes, field, forest, hill, hills, ice, inside, jungle, lava, lightforest, marsh, metal, mire, mountain,
  noswim, notset, ocean, plateau, river, rock, ruins, sandy, sewer, shadow, stream, swamp, swim, taiga,
  thickforest, town, tundra, underground, underwater, wasteland, water.

### Licence

- **The built-in tilesets carry no licence.** MudForge's GitHub repository (`Coffee-Nerd/MudForge`) has
  no licence and no client source; the art is served with the web client. So we took **only the format,
  the grid and the terrain names** (facts needed to fit the client), and **no pixels**.
- The only art credit in the client is "Tile art: the Urizen 1Bit Tileset by vurmux (CC0)". It belongs to
  the separate "ASCII True Colour and 1-bit tiles" map style, not to Graphical RPG mode. We used none of it.
- Our tiles are drawn by `scripts/map/sw_tileset.py`: painters that place pixels from a seeded random
  generator, and hand-drawn ASCII icons. No AI image generation. They are the project's own work, under the
  project's licence.

## What this pass draws

- **Floors** (3 each) for all 45 MudForge terrain names, each from a Star Wars place: Tatooine's Dune Sea
  (desert, dunes), Mos Eisley (town), Coruscant permacrete (city), the Ring of Kafrene's deck (metal),
  Endor (forest), Dagobah (swamp, darkforest), Kashyyyk (thickforest), Yavin 4 (jungle), Naboo (field),
  Hoth (ice, tundra), Mustafar (lava), Ilum (crystal), Kamino (ocean), Mon Cala (underwater), Bespin
  (air, cloud), Wroona's blue sand (beach), Korriban (wasteland, catacomb), Dathomir (shadow).
- **Walls** (top and front, 2 each) for the 11 walled MudForge terrains and the walled LotJ places.
- **LotJ places**, with the MudForge terrain each would be sent as in `MudForge.Map.Terrains`
  (`pack.json` → `lotj.terrains`):

  | LotJ terrain | MudForge terrain | Look |
  |---|---|---|
  | spaceport | city | permacrete with landing lines and circles |
  | hangar | metal | deck plates, hazard stripes, tie-down rings |
  | cantina | inside | warm scuffed tiles under amber lamps |
  | ship | metal | a freighter's off-white corridor |
  | cockpit | metal | dark deck with console glow, viewport walls |
  | space | air | a starfield, now and then a nebula |
  | academy | metal | the Newbie Academy's white tiles, blue guide line |

- **Place signs** (`lotj.places`): hotel, bank, bacta, library, workshop, locker (LotJ HELP 8 room tags),
  shop, cantina, hangar, spaceport, academy. A 16 x 16 holo plate with the deck's phosphor rim.

LotJ does not send a room's terrain yet (`docs/lotj-feedback.md` §1.3), and its sector names are not
documented in the help. These names follow the places the repo already knows: the starter map
(Ring of Kafrene, the Newbie Academy, the Rusty Jawa Cantina, the Shadowhaven Hotel, the Ship Rental
Garage), the room tags and the public galaxy's planets.

## Keys for LotJ's game data (DATA-02)

`docs/data-request/schema.md` (DATA-02) gives rooms a `sector` and `services`, and areas a `theme`.
`pack.json` maps each value to a tile, so LotJ's data slots in when it arrives:

- `lotj.sectors`: every terrain name, plus SMAUG's sector names (`water_swim` → swim,
  `water_noswim` → noswim, `oceanfloor` → underwater, `dunno` → notset...).
- `lotj.themes`: city, spaceport, cantina, jungle, desert, swamp, ice, forest, mountains, underground,
  station (→ metal), ship, ruins, academy, hangar, space...
- `lotj.services`: shop, bank, workshop, hotel, garage and shipyard (→ hangar sign), hospital (→ bacta)...

Which terrain a room gets (`pick_terrain` in the generator): its sector, unless its area's theme is the
same kind of place (indoors: inside, building, metal, cantina, ship, cockpit, academy, hangar; streets:
city, town, spaceport), when the theme wins. So an `inside` room of a `cantina` area is cantina floor,
while a `desert` room by a `spaceport` stays desert. With no sector the theme decides; with neither,
`notset`. Names are read in any case.

## Not in this pass

- The second sheet (`sprites`): trees and rocks on open ground, small details, fringes between terrains,
  doors, roofs and furniture. MudForge's packs need it to draw those; ours has none yet.
- Using it in the client. MudForge lets a package bring creature and race figures, but "not yet" its
  own ground tiles, and a plugin has no call for it (`docs/mudforge-questions.md` 3.5). The place signs
  could already serve as `defineMapFlag` icons on MudForge's map.
