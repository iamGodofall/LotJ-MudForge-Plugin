# Faction consoles

Each deck theme is a whole console from one Star Wars culture: the same
layout, another machine. Code: `src/domain/deck-themes.lua` (tokens, lore,
clan suggestion) and the `[data-hw=…]` rules in
`src/adapters/ui/lotj-deck.lua`.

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

## The consoles

| Console | Hardware (`hw`) | Keys | Panels and screens | Title type | Made for |
|---|---|---|---|---|---|
| NEUTRAL | freighter | chunky bevelled caps | ribbed warm hull, rivets, amber CRT scanlines | Bruno Ace SC | A Neutral Government; smugglers |
| REPUBLIC | senate | white caps on a coloured band | white plating, Republic-red top rule, blue holograms | Michroma | The Galactic Republic |
| JEDI ORDER | temple | round bronze stones | sandstone, double bronze frames, holocron-blue glow | Cinzel | The Jedi Order |
| SEPARATIST | droid | hexagonal ochre plates | Geonosian asymmetric curves, honeycomb hull, amber sensors | Audiowide | Confederacy of Independent Systems |
| EMPIRE | bridge | white square keys with an LED strip | gunmetal vents, cut-corner green vector screens | Orbitron | (no clan in the game now) |
| REBELLION | rebel | grey metal with an orange tab | squadron stripe, stencil titles, green targeting CRT | Saira Stencil One | rebels, resistance |
| MANDALORIAN | beskar | brushed beskar with a clan-red edge | T-visor notch in every plate, red head bar | Teko | Mandalorian clans, bounty hunters |
| HUTT CARTEL | palace | gold gems | gold arches, ornate double gold, swamp-green screens | Marcellus SC | Hutt kajidics, cartels |
| SITH | sith | black glass with a crimson edge | obsidian shards, crimson glow | Cinzel | Sith, dark-side orders |
| BLACK SUN | syndicate | neon outline keys | black glass, a gold sun in each corner | Oxanium | crime syndicates |
| NABOO ROYAL | royal | chrome pills with a yellow band | polished chrome, art-deco curves | Poiret One | Naboo, royal houses |
| MON CALAMARI | reef | ocean-glass pebbles | organic hulls, porthole screens | Exo 2 | Mon Cala navy |
| FIRST ORDER | order | white outline keys, red on hover | glossy black, thin red command lines | Rajdhani | First Order |
| PIRATES | scrap | crooked, patched caps | dashed seams, bolts, rust red | Share Tech Mono | Lorellian Raiders; pirates |
| CORPORATE | racer | sleek steel pills | glossy steel, soft shadows | Bruno Ace SC | Durafly; shipyards, guilds |
| ARMS MAKER | armory | heavy olive caps | hazard-striped heads, stencil type | Russo One | Merr-Sonn Munitions; arms makers |

The pads (Datapad, Console, Holocron, tutorial, Navigation, Comms Hub) take
the same console's colours (`pad` tokens).
