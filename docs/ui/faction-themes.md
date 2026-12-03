# Faction consoles

Each deck theme is a whole console from one Star Wars culture: the same
layout, another machine. Every console changes the material of the panels,
the section labels, the frames, the keys and the screens, not just colours. Code: `src/domain/deck-themes.lua` (tokens, lore,
clan suggestion) and the `[data-hw=…]` rules in
`src/adapters/ui/lotj-deck.lua`.

To see one, build the local preview (`python scripts/dev/build_preview.py
--serve`) and open `deck.html#<scene>:<console>`, e.g. `#helm:sith`; the deck's
THEME menu switches it in place. The preview is the design reference.

Any player may pick any console. When GMCP `Char.Info` names the character's
clan, the theme menu stars the console whose lore the clan resembles
(`suggest(clan)`): first the clans a console was made for, then faction words
in the clan's name, then generic ones such as "house of" or "corp".

## What the films, series and games show

- **Original trilogy, the "used future":** physical controls, chunky LED and
  dial hardware, simple vector graphics that read as lived-in rather than
  polished ([Reactor](https://reactormag.com/buttons-dials-switches-and-the-aesthetics-of-star-wars/),
  [AV Club](https://www.avclub.com/read-this-get-a-handle-on-the-history-of-analog-sci-fi-1798280151),
  [Gizmodo AU](https://gizmodo.com.au/?p=881738)).
- **Empire:** the TIE display framed in a hexagonal screen, an old
  NASA-control-room feel, backlit LED buttons instead of keyboards
  ([HUDS+GUIS, Andor S2](https://hudsandguis.com/home/2026/andor-s2),
  [HUDS+GUIS, Mandalorian S2](https://hudsandguis.com/home/2021/mandalorian-season-2-ui)).
  Sleek and sterile, grey and black ([Style Magazine](https://stylemagazine.com/news/2017/dec/12/building-empire-exploring-architecture-star-wars)).
- **Squadrons' cockpits** are drawn as if ILM built the props in the 1970s,
  each New Republic cockpit unique ([PC Gamer](https://www.pcgamer.com/star-wars-squadrons-cockpits-will-look-like-they-were-built-in-the-70s)).
- **Jedi:** the Delta-7 was stripped to few, very responsive controls for
  Force-aided pilots ([StarWars.com Databank](https://www.starwars.com/databank/jedi-starfighter),
  [Bell of Lost Souls](https://www.belloflostsouls.net/2023/04/star-wars-the-ship-that-helped-the-jedi-fall-the-jedi-starfighter-breakdown.html)).
- **Separatists:** the droids are Geonosian designs, insect-like and organic
  ([StarWars.com Databank, battle droid](https://www.starwars.com/databank/battle-droid),
  [Giant Freakin Robot](https://giantfreakinrobot.com/?p=692018)).
- **Naboo:** Classical and Art Nouveau curves, "Raygun Gothic" chrome ships.
  **Hutts:** rounded Brutalist forms with Byzantine shapes
  ([Gizmodo](https://gizmodo.com/star-wars-the-phantom-menace-25-best-moments-1851483303/13),
  [Domus](https://domusweb.it/en/architecture/2021/04/21/the-architecture-of-star-wars.html)).
- **Mandalorians:** Doug Chiang's team took 1920s Chicago and pushed it 20%
  further ([Motion Picture Association](https://www.motionpictures.org/2026/06/the-mandalorian-and-grogu-production-designer-doug-chiang/)).

- **Industry by material** (what a clan does shows in what its consoles are
  made of):
  - **Mining guilds** work deep pits and refineries (Kessel's look came from
    open-cast copper mines and the sulphur springs of Dallol), so their rigs
    are oxidized iron and ochre dirt ([StarWars.com Databank, Mining Guild](https://www.starwars.com/databank/mining-guild),
    [Archivum, spice mines of Kessel](https://starwars.archivum.wiki/article/Spice_mines_of_Kessel)).
  - **Shipbreakers and small workshops** live on Bracca-like scrapyards:
    corroded, rain-streaked steel, work lights ([StarWars.com Databank, Bracca](https://www.starwars.com/databank/bracca),
    [Nerdist, The Art of Jedi: Fallen Order](https://nerdist.com/article/exclusive-images-the-art-of-star-wars-jedi-fallen-order/)).
  - **Big shipyards** such as Kuat Drive Yards are industrial-scale and clean:
    white plasteel panels, seams and safety markings ([CultureSlate](https://cultureslate.com/news/the-star-wars-shipyard-that-built-the-republic-and-imperial-navy)).

Every panel and key draws its own wear with a CSS Paint API worklet
(`lotj-wear` in `src/adapters/ui/lotj-graphics.lua`, shaped with
simplex-noise). Corrosion bites in at every corner and at spots along the
edges: a rust stain, a ring of bare metal where the paint flaked, rust with a
dark pitted core, flecks, paint worn thin along the edges, faint scratches,
rust drips from the top and grime at the bottom. The browser repaints it at
the element's own size, so a wider window or a resized panel gets a new
drawing; nothing is an image and nothing repeats as a tile. Each element has
its own seed (from its id, or a key's words). The console sets how worn
(`--wear-amount`), how deep (`--wear-edge`), the colours (`--wear-rust`,
`--wear-pit`, `--wear-chip`), drips and grime: salvage and scrap are eaten
through, the Senate and the Jedi Order are nearly clean.

## The consoles

| Console | Hardware (`hw`) | Keys | Panels and screens | Title type | Made for |
|---|---|---|---|---|---|
| NEUTRAL | freighter | chunky bevelled caps | ribbed warm hull, rivets, amber CRT scanlines | Bruno Ace SC | A Neutral Government; smugglers |
| REPUBLIC | senate | white caps on a coloured band | white plating, Republic-red top rule, blue holograms | Michroma | The Galactic Republic |
| JEDI ORDER | temple | round bronze stones | sandstone, double bronze frames, holocron-blue glow | Cinzel | The Jedi Order |
| SEPARATIST | droid | hexagonal ochre plates | Geonosian asymmetric curves, honeycomb hull, amber sensors | Audiowide | Confederacy of Independent Systems |
| EMPIRE | bridge | white square keys with an LED strip | gunmetal vents, cut-corner green vector screens | Orbitron | (no clan in the game now) |
| REBELLION | rebel | grey metal with an orange tab | squadron stripe, stencil titles, green targeting CRT | Saira Stencil One | rebels, resistance |
| MANDALORIAN | beskar | painted charcoal with a clan-red edge and a glow of the key's colour | beskar (smooth Damascus waves) only where it must be tough: the frame, the top plate and the screen rims; matte charcoal panels with curved corners and salmon-red pinstripes; T-visor marks, amber light grids, slat vent, forge-sigil badge | Teko | Mandalorian clans, bounty hunters |
| HUTT CARTEL | palace | gold gems | gold arches, ornate double gold, swamp-green screens | Marcellus SC | Hutt kajidics, cartels |
| SITH | sith | black glass with a crimson edge | obsidian shards, crimson glow | Cinzel | Sith, dark-side orders |
| BLACK SUN | syndicate | neon outline keys | black glass, a gold sun in each corner | Oxanium | crime syndicates |
| NABOO ROYAL | royal | chrome pills with a yellow band | polished chrome, art-deco curves | Poiret One | Naboo, royal houses |
| MON CALAMARI | reef | ocean-glass pebbles | organic hulls, porthole screens | Exo 2 | Mon Cala navy |
| FIRST ORDER | order | white outline keys, red on hover | glossy black, thin red command lines | Rajdhani | First Order |
| PIRATES | scrap | crooked, patched caps | dashed seams, bolts, rust red | Share Tech Mono | Lorellian Raiders; pirates |
| SHIPYARD | plasteel | white plasteel caps with a coloured edge | white plasteel panels with seams, dark screens in white bezels, orange safety rules | Michroma | Durafly; big shipyards and engineering corps |
| ARMS MAKER | armory | heavy olive caps | hazard-striped heads, stencil type | Russo One | Merr-Sonn Munitions; arms makers |
| MINING | mining | chunky worn caps with dirt and a coloured top edge | oxidized iron, ochre dirt, four bolts per plate, hazard-tab labels, dusty CRT | Staatliches | mining guilds and consortiums |
| SALVAGE | salvage | steel caps with a strip of tape, rust streaks | corroded steel, rain streaks, yellow tape labels, work-light rule | Share Tech Mono | shipbreakers, scrap crews, back-alley workshops |

The pads (Datapad, Console, Holocron, tutorial, Navigation, Comms Hub) take
the same console's colours (`pad` tokens).

## Key colours

Keys of one colour sit side by side, and the top bar's **KEY COLOURS**
legend says what each colour means: amber acts here, blue looks, talks and
travels, green is money and storage, red is risky or final, and dark keys are
quiet tools. Every console keeps these colours on its keys (as a band, an
edge, an LED strip or the cap itself).
