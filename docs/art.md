# Generated art (ART-01)

Painted parts of the deck (the canopy frames first) come from [Recraft](https://www.recraft.ai/docs)
through `scripts/art/recraft.py`. Every image keeps its prompt, model and cost in the
`manifest.json` next to it, so it can be made again or changed later.

## Token

The script reads `RECRAFT_API_TOKEN`, else `~/.config/lotj/recraft-token`. The token never goes
into the repository, the manifest or the output. Create it at
<https://www.recraft.ai/app/api/api-keys> (API units are prepaid: $1 = 1,000 units).

## Cost (Recraft's API price list, 2026-12-07)

| What | Model | Price |
| --- | --- | --- |
| Raster image | `recraftv4_1` | $0.035 |
| Vector (SVG) image | `recraftv4_1_vector` | $0.08 |
| Custom style from references | `POST /styles` | $0.005 |

## Canopy frames

The canopy's glass is painted flat green (`#00ff00`) and cut out with the chroma key, so the
deck's live stars, reticle and contacts show through:

```sh
python scripts/art/recraft.py generate --name neutral --out scratch/art/cockpit --size 2:1 --n 2 \
  --prompt "..."
python scripts/art/recraft.py key scratch/art/cockpit/neutral-1.png scratch/art/cockpit/neutral-1-cut.png
```
