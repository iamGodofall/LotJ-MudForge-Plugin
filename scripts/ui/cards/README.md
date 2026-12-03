# Console card generators

`python scripts/ui/cards/build_gallery.py` draws every console card and phone screen into one local page, `scratch/preview/cards.html` (ignored), with the SVGs next to it in `cards/`. Each card is anchored by its name (`cards.html#fig04_combate`).

Each key is one command of a catalog station; its label and hint come from the help syntax in `docs/ui/command-ui.json`. The SVGs carry the depth look (gradient caps, glow and shadow filters). A single generator (`python fig04.py` from this folder) writes only its own cards; `LOTJ_CARDS_OUT` moves the folder.

The deck screens are the other local page: `python scripts/dev/build_preview.py --serve` (`deck.html#<scene>:<console>`).
