"""Draw the LotJ Star Wars map tileset (MAP-05) in MudForge's map-art format.

MudForge's Graphical RPG mode ships three tilesets (Emberfall, Greenwood,
Gravemoor), each a pack.json plus a tiles.png of 16 x 16 ground tiles in 32
columns. A terrain names its floor tiles as [first, count]; walled terrains
(roofed buildings and town streets) add the top and the face of their walls,
"top" and "front", also as [first, count]. This script draws our own tiles in
that format and grid, for every terrain name MudForge knows plus LotJ's own
places. Every pixel comes from the code below: hand-written painters and
hand-drawn ASCII icons, seeded so the sheet is the same on every run. No AI
image generation, and no pixels of MudForge's art (its tilesets carry no
licence; we reuse only the format, the grid and the terrain names).

    python scripts/map/sw_tileset.py          # write assets/map-art/lotj/
    python scripts/map/sw_tileset.py --check  # fail when those files are out of date
"""
import html
import json
import math
import pathlib
import random
import sys

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "map-art" / "lotj"
SIZE = 16
COLUMNS = 32
FLOORS = 3
WALLS = 2


# --- colour helpers -------------------------------------------------------

def rgb(hexcode):
    hexcode = hexcode.lstrip("#")
    return tuple(int(hexcode[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def shade(c, f):
    """f < 1 darkens, f > 1 lightens toward white."""
    if f <= 1:
        return tuple(round(v * f) for v in c)
    return mix(c, (255, 255, 255), f - 1)


class Tile:
    """A 16 x 16 tile. Writes wrap at the edges, so every floor tiles seamlessly."""

    def __init__(self, colour=None):
        self.px = [[None] * SIZE for _ in range(SIZE)]
        if colour is not None:
            self.fill(colour)

    def set(self, x, y, c):
        self.px[y % SIZE][x % SIZE] = c

    def get(self, x, y):
        return self.px[y % SIZE][x % SIZE]

    def fill(self, c):
        for y in range(SIZE):
            for x in range(SIZE):
                self.px[y][x] = c

    def rect(self, x, y, w, h, c):
        for j in range(h):
            for i in range(w):
                self.set(x + i, y + j, c)

    def hline(self, x, y, w, c):
        self.rect(x, y, w, 1, c)

    def vline(self, x, y, h, c):
        self.rect(x, y, 1, h, c)

    def texture(self, rng, shades, weights=None):
        for y in range(SIZE):
            for x in range(SIZE):
                self.px[y][x] = rng.choices(shades, weights)[0]

    def speckle(self, rng, colours, count):
        for _ in range(count):
            self.set(rng.randrange(SIZE), rng.randrange(SIZE), rng.choice(colours))

    def blob(self, cx, cy, r, c):
        for j in range(-r, r + 1):
            for i in range(-r, r + 1):
                if i * i + j * j <= r * r + r * 0.6:
                    self.set(cx + i, cy + j, c)

    def ascii(self, rows, palette, x0=0, y0=0):
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch != ".":
                    self.px[y0 + j][x0 + i] = palette[ch]

    def image(self):
        img = Image.new("RGBA", (SIZE, SIZE))
        img.putdata([(c[0], c[1], c[2], 255) if c else (0, 0, 0, 0)
                     for row in self.px for c in row])
        return img


# --- shared painters ------------------------------------------------------

def ground(base, rng, spread=(0.86, 1.0, 1.0, 1.1), weights=None):
    t = Tile()
    t.texture(rng, [shade(base, f) for f in spread], weights)
    return t


def ripples(t, rng, colour, lines=2, amp=1.0, phase=None):
    phase = rng.random() * 6.28 if phase is None else phase
    for k in range(lines):
        y0 = 3 + k * (SIZE // lines) + rng.randrange(2)
        for x in range(SIZE):
            t.set(x, y0 + round(amp * math.sin(phase + x * 2 * math.pi / SIZE)), colour)


def tufts(t, rng, colour, tip, count):
    for _ in range(count):
        x, y = rng.randrange(SIZE), rng.randrange(SIZE)
        t.set(x, y, colour)
        t.set(x, y - 1, tip)


def plates(t, seam, hi, step=8, rivet=None, offset=0):
    for k in range(0, SIZE, step):
        t.hline(0, k + offset, SIZE, seam)
        t.vline(k + offset, 0, SIZE, seam)
        t.hline(0, k + offset + 1, SIZE, hi)
    if rivet:
        for k in range(0, SIZE, step):
            for m in range(0, SIZE, step):
                t.set(k + offset + 2, m + offset + 3, rivet)
                t.set(k + offset + step - 2, m + offset + step - 2, rivet)


def hazard(t, y, h, a=rgb("#e8b423"), b=rgb("#1d1b18")):
    for j in range(h):
        for x in range(SIZE):
            t.set(x, y + j, a if ((x + j) // 2) % 2 == 0 else b)


def stars(t, rng, count, colours):
    for _ in range(count):
        x, y = rng.randrange(SIZE), rng.randrange(SIZE)
        c = rng.choice(colours)
        t.set(x, y, c)
        if rng.random() < 0.12:
            dim = shade(c, 0.45)
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                t.set(x + dx, y + dy, dim)


def cracks(t, rng, colour, count, length=6):
    for _ in range(count):
        x, y = rng.randrange(SIZE), rng.randrange(SIZE)
        for _ in range(length):
            t.set(x, y, colour)
            x += rng.choice((1, 1, 0, -1))
            y += rng.choice((1, 0, 0, 1))


def wall_top(base, trim, rng, glow=None, variant=0):
    """A wall seen from above: its cap, with a lit trim along the room side."""
    t = ground(base, rng, (0.92, 1.0, 1.0, 1.04))
    t.hline(0, 0, SIZE, shade(base, 1.18))
    t.hline(0, SIZE - 2, SIZE, trim)
    t.hline(0, SIZE - 1, SIZE, shade(trim, 0.6))
    for x in range(0, SIZE, 4):
        t.set(x + variant * 2, 7, shade(base, 0.7))
    if glow:
        t.set(4 + variant * 6, SIZE - 2, glow)
    return t


def wall_face(base, seam, rng, light=None, variant=0, panel=8):
    """A wall seen from the front: panels, a footing and, maybe, a light."""
    t = ground(base, rng, (0.95, 1.0, 1.0, 1.05))
    t.hline(0, 0, SIZE, shade(base, 1.25))
    for x in range(variant * 4, SIZE + variant * 4, panel):
        t.vline(x, 1, SIZE - 4, seam)
    t.hline(0, SIZE - 4, SIZE, seam)
    t.rect(0, SIZE - 3, SIZE, 3, shade(base, 0.6))
    if light:
        t.rect(3 + variant * 7, 5, 3, 2, light)
        t.hline(3 + variant * 7, 7, 3, shade(light, 0.5))
    return t


# --- terrain painters: natural ground --------------------------------------
# Each painter takes (rng, variant) and returns a Tile. The comments name the
# Star Wars place each look comes from.

def sand(base, ridge, pebble=None, amp=1.0, lines=2):
    def paint(rng, v):
        t = ground(rgb(base), rng)
        ripples(t, rng, rgb(ridge), lines, amp)
        if pebble:
            t.speckle(rng, [rgb(pebble)], 2 + v)
        return t
    return paint


def grass(base, blade, tip, flowers=(), contour=None):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.85, 0.95, 1.0, 1.08))
        tufts(t, rng, rgb(blade), rgb(tip), 9)
        if flowers:
            t.speckle(rng, [rgb(f) for f in flowers], 1 + v)
        if contour:
            ripples(t, rng, rgb(contour), 1, 2.0)
        return t
    return paint


def woods(base, litter, accent, roots=None):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.8, 0.92, 1.0, 1.06))
        for _ in range(4):  # fern fronds: small chevrons
            x, y = rng.randrange(SIZE), rng.randrange(SIZE)
            for k in range(3):
                t.set(x - k, y + k, rgb(litter))
                t.set(x + k, y + k, rgb(litter))
        t.speckle(rng, [rgb(accent)], 3 + v)
        if roots:
            cracks(t, rng, rgb(roots), 2, 8)
        return t
    return paint


def wet(base, pool, reed, bubbles=None):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.85, 0.95, 1.0, 1.05))
        t.blob(rng.randrange(SIZE), rng.randrange(SIZE), 2 + v % 2, rgb(pool))
        t.speckle(rng, [shade(rgb(pool), 1.3)], 2)
        tufts(t, rng, rgb(reed), shade(rgb(reed), 1.3), 4)
        if bubbles:
            t.speckle(rng, [rgb(bubbles)], 3)
        return t
    return paint


def water(base, crest, deep=None, sparkle="#e6f6ff"):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.9, 1.0, 1.0, 1.04))
        if deep:
            t.blob(rng.randrange(SIZE), rng.randrange(SIZE), 3, rgb(deep))
        for _ in range(4):  # wave dashes
            x, y = rng.randrange(SIZE), rng.randrange(SIZE)
            t.hline(x, y, 3, rgb(crest))
            t.set(x + 1, y - 1, shade(rgb(crest), 1.2))
        t.speckle(rng, [rgb(sparkle)], 1 + v)
        return t
    return paint


def rock(base, edge, light, boulders=0):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.82, 0.94, 1.0, 1.08))
        for _ in range(3):  # facets: a dark edge with a lit rim above it
            x, y = rng.randrange(SIZE), rng.randrange(SIZE)
            w = 3 + rng.randrange(4)
            t.hline(x, y, w, rgb(edge))
            t.hline(x + 1, y - 1, w - 1, rgb(light))
        for _ in range(boulders):
            x, y = rng.randrange(SIZE), rng.randrange(SIZE)
            t.blob(x, y, 2, shade(rgb(base), 1.15))
            t.hline(x - 1, y + 2, 3, rgb(edge))
        return t
    return paint


def snow(base, shadow, glint):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.95, 1.0, 1.0, 1.0))
        ripples(t, rng, rgb(shadow), 2, 1.5)
        t.speckle(rng, [rgb(glint)], 3 + v)
        return t
    return paint


def ice(base, crack, glint):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.94, 1.0, 1.0, 1.06))
        cracks(t, rng, rgb(crack), 2, 7)
        for k in range(3):  # a polished streak
            t.set(3 + k + v * 3, 3 + k, rgb(glint))
        return t
    return paint


def lava(crust, flow, hot):
    def paint(rng, v):
        t = ground(rgb(crust), rng, (0.75, 0.9, 1.0, 1.1))
        phase = rng.random() * 6.28
        for x in range(SIZE):  # one molten river across the crust
            y = 8 + round(3 * math.sin(phase + x * 2 * math.pi / SIZE))
            for dy in (-1, 0, 1):
                t.set(x, y + dy, rgb(flow))
            t.set(x, y, rgb(hot))
        t.speckle(rng, [rgb(flow)], 3 + v)
        return t
    return paint


def crystal(base, shard, glow):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.8, 0.95, 1.0, 1.1))
        for _ in range(2 + v % 2):
            x, y = rng.randrange(SIZE), rng.randrange(SIZE)
            for k in range(3):  # a shard: tall in the middle, short at the sides
                t.vline(x + k, y + abs(k - 1), 5 - abs(k - 1) * 2, rgb(shard))
            t.set(x + 1, y + 1, rgb(glow))
        return t
    return paint


def sky(base, cloud, light):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.97, 1.0, 1.0, 1.02))
        for _ in range(2 + v):
            x, y = rng.randrange(SIZE), rng.randrange(SIZE)
            t.hline(x, y, 6, rgb(cloud))
            t.hline(x + 2, y - 1, 3, rgb(light))
        return t
    return paint


def puffs(base, cloud, rim):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.96, 1.0, 1.0, 1.03))
        for _ in range(3):
            x, y = rng.randrange(SIZE), rng.randrange(SIZE)
            t.blob(x, y, 2 + rng.randrange(2), rgb(cloud))
            t.hline(x - 1, y - 2, 3, rgb(rim))
        return t
    return paint


def depths(base, kelp, bubble):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.9, 1.0, 1.0, 1.05))
        x = rng.randrange(SIZE)
        for y in range(SIZE):  # a frond of kelp swaying across the tile
            t.set(x + round(math.sin(y / 2.0)), y, rgb(kelp))
        for _ in range(2 + v):
            bx, by = rng.randrange(SIZE), rng.randrange(SIZE)
            t.set(bx, by, rgb(bubble))
            t.set(bx + 1, by - 2, rgb(bubble))
        return t
    return paint


def space(base, colours, nebula):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.9, 1.0, 1.0, 1.0))
        if v == 2:
            t.blob(rng.randrange(SIZE), rng.randrange(SIZE), 3, rgb(nebula))
        stars(t, rng, 5 + v * 2, [rgb(c) for c in colours])
        return t
    return paint


# --- terrain painters: built floors ----------------------------------------

def permacrete(base, seam, hi, marks=(), light=None):
    """Coruscant permacrete, Kafrene deck, a hangar: plates with seams."""
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.94, 1.0, 1.0, 1.04))
        plates(t, rgb(seam), rgb(hi), 8, offset=v % 2 * 4)
        t.speckle(rng, [shade(rgb(base), 0.8)], 3)
        for mark in marks:
            mark(t, rng, v)
        if light and v == 1:
            t.set(4, 12, rgb(light))
        return t
    return paint


def grating(base, bar, gap, rivet):
    """Durasteel deck grating, as on a space station's walkway."""
    def paint(rng, v):
        t = Tile(rgb(base))
        for y in range(SIZE):
            for x in range(SIZE):
                if (x + v) % 4 == 0 or y % 8 == 0:
                    t.set(x, y, rgb(bar))
                elif y % 2 == 1 and x % 4 != 2:
                    t.set(x, y, rgb(gap))
        plates(t, shade(rgb(bar), 0.7), shade(rgb(bar), 1.2), 8, rgb(rivet))
        return t
    return paint


def tiles(base, grout, accent=None, step=4):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.95, 1.0, 1.0, 1.03))
        for k in range(0, SIZE, step):
            t.hline(0, k, SIZE, rgb(grout))
            t.vline(k + (v % 2) * (step // 2), 0, SIZE, rgb(grout))
        if accent:
            t.rect(5 + v * 2, 5, 2, 2, rgb(accent))
        return t
    return paint


def slabs(base, seam, moss=None, glyph=None):
    """Old stone: Jedi temple ruins, a Sith tomb on Korriban."""
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.86, 0.95, 1.0, 1.08))
        t.hline(0, 0, SIZE, rgb(seam))
        t.hline(0, 8, SIZE, rgb(seam))
        t.vline(5 + v, 0, 8, rgb(seam))
        t.vline(11 - v, 8, 8, rgb(seam))
        cracks(t, rng, shade(rgb(seam), 0.9), 1, 5)
        if moss:
            t.speckle(rng, [rgb(moss)], 5)
        if glyph:
            t.ascii(["#.#", ".#.", "#.#"], {"#": rgb(glyph)}, 2 + v * 3, 3)
        return t
    return paint


def adobe(base, rut, stone):
    """Mos Eisley: packed sand streets between domed walls."""
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.9, 1.0, 1.0, 1.06))
        t.hline(0, 4 + v, SIZE, rgb(rut))
        t.hline(0, 11 + v % 2, SIZE, rgb(rut))
        t.speckle(rng, [rgb(stone)], 4)
        return t
    return paint


def channel(base, water_c, grime):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.85, 0.95, 1.0, 1.05))
        t.rect(0, 6, SIZE, 4, rgb(water_c))
        t.hline(0, 6, SIZE, shade(rgb(water_c), 1.3))
        t.hline(0, 5, SIZE, shade(rgb(base), 0.6))
        t.hline(0, 10, SIZE, shade(rgb(base), 0.6))
        t.speckle(rng, [rgb(grime)], 4 + v)
        return t
    return paint


def dirt(base, prop, pebble):
    """Mining tunnels: packed earth with a timber or durasteel prop."""
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.8, 0.93, 1.0, 1.08))
        t.speckle(rng, [rgb(pebble)], 6)
        if v == 1:
            t.hline(0, 12, SIZE, rgb(prop))
        return t
    return paint


def gloom(base, wisp):
    def paint(rng, v):
        t = ground(rgb(base), rng, (0.8, 1.0, 1.0, 1.1))
        cracks(t, rng, rgb(wisp), 2 + v, 4)
        return t
    return paint


def landing_marks(t, rng, v):
    yellow = rgb("#e8c13a")
    if v == 0:
        t.rect(0, 7, SIZE, 2, yellow)  # a guide line
    elif v == 1:
        for x in range(SIZE):  # an arc of a landing circle
            y = 15 - round(math.sqrt(max(0, 225 - (x - 15) ** 2)) * 0.9)
            t.set(x, y, yellow)
    else:
        t.blob(10, 5, 2, rgb("#3d3a36"))  # an oil stain


def hangar_marks(t, rng, v):
    if v == 0:
        hazard(t, 12, 3)
    elif v == 1:
        t.blob(8, 8, 2, rgb("#2a2c30"))  # a tie-down ring
        t.blob(8, 8, 1, rgb("#8a8f96"))
    else:
        t.rect(2, 2, 2, 12, rgb("#d9dde2"))  # a painted bay number stripe


def cantina_floor(rng, v):
    """The Rusty Jawa: warm, scuffed tiles under amber lamps."""
    t = tiles("#5a3a24", "#2d1c12", None, 8)(rng, v)
    t.blob(4 + v * 4, 4 + v * 3, 1, rgb("#a8652d"))  # a ring of spilled ale
    t.speckle(rng, [rgb("#7b5030")], 4)
    return t


def ship_floor(rng, v):
    """A freighter's corridor: off-white deck panels and a centre strip."""
    t = ground(rgb("#c9c6bd"), rng, (0.96, 1.0, 1.0, 1.02))
    t.vline(0, 0, SIZE, rgb("#8b8a84"))
    t.hline(0, 0, SIZE, rgb("#8b8a84"))
    t.rect(6, 0, 4, SIZE, rgb("#9a9890"))
    for y in range(2 + v, SIZE, 4):
        t.hline(7, y, 2, rgb("#6e6d68"))
    return t


def cockpit_floor(rng, v):
    t = ground(rgb("#2b2f36"), rng, (0.95, 1.0, 1.0, 1.04))
    plates(t, rgb("#1b1e23"), rgb("#3a3f47"), 8)
    t.rect(3 + v * 4, 3, 2, 1, rgb("#ff5a45"))  # console glow on the deck
    t.rect(10 - v, 11, 2, 1, rgb("#3fd0ff"))
    return t


def academy_floor(rng, v):
    """The Newbie Academy: clean white tiles with a blue guide line."""
    t = tiles("#e3e8ee", "#b8c2cd", None, 8)(rng, v)
    t.rect(0, 7, SIZE, 2, rgb("#3a7bd5") if v != 2 else rgb("#e3e8ee"))
    return t


def tower_face(rng, v):
    """Coruscant: a tower face, rows of lit and dark windows."""
    t = wall_face(rgb("#5d6168"), rgb("#3b3e44"), rng, None, v, panel=16)
    for y in (3, 7):
        for x in range(1 + v, SIZE, 4):
            t.rect(x, y, 2, 2, rgb("#ffd35c") if rng.random() < 0.6 else rgb("#1b1e23"))
    return t


def adobe_face(rng, v):
    """Mos Eisley: a rounded adobe wall, a dark arched doorway on one of them."""
    t = ground(rgb("#d8b88a"), rng, (0.94, 1.0, 1.0, 1.04))
    t.hline(0, 0, SIZE, rgb("#f0dcb8"))
    t.hline(0, 1, SIZE, rgb("#e6caa0"))
    t.rect(0, SIZE - 3, SIZE, 3, rgb("#a8895e"))
    if v == 0:
        t.ascii(["..####..", ".######.", "########", "########", "########", "########",
                 "########", "########", "########", "########", "########"],
                {"#": rgb("#3a2a1c")}, 4, 4)
    else:
        t.blob(8, 6, 2, rgb("#a8895e"))  # a moisture vent
        t.hline(6, 6, 5, rgb("#6e5a3e"))
    return t


# --- the terrain table -------------------------------------------------------
# name: (painter, walls, liquid, light). Walls are (top, front) painters taking
# (rng, variant). Light follows MudForge's fields: ambient 0 open sky, 1 lamp
# lit indoors, 2 dark below ground, 3 under water, 4 glowing; wall is how much
# the terrain's walls or growth block light; glow is an RGB of its own light.

def walls(base, trim, seam, glow=None, light=None):
    return (lambda rng, v: wall_top(rgb(base), rgb(trim), rng, rgb(glow) if glow else None, v),
            lambda rng, v: wall_face(rgb(base), rgb(seam), rng, rgb(light) if light else None, v))


def light(ambient=0, wall=0, glow=None):
    return {"ambient": ambient, "wall": wall, "glow": glow}


TERRAINS = {
    # Open sky, high above Bespin; cloud is Cloud City's sea of cloud.
    "air": (sky("#7fb6e6", "#d8ecfa", "#ffffff"), None, False, light()),
    "cloud": (puffs("#e9a37a", "#f6d3b5", "#fff0e0"), None, False, light()),
    # Wroona's blue sand beaches.
    "beach": (sand("#b9d3dd", "#8fb3c3", "#f3efe4"), None, False, light()),
    "building": (tiles("#9a958a", "#6d695f", "#c8b98a"),
                 walls("#7a766c", "#d7c79a", "#5a574f", light="#f2d27a"), False, light(1, 1)),
    # A Sith tomb in the Valley of the Dark Lords.
    "catacomb": (slabs("#5b3a35", "#2c1a18", glyph="#9c2b22"),
                 walls("#4a2e2a", "#7a1f18", "#2c1a18", light="#c83a22"), False, light(2, 1)),
    "cave": (rock("#4b4640", "#2a2723", "#6b655c"),
             walls("#3e3a35", "#5c564e", "#24221f"), False, light(2, 1)),
    # Coruscant: permacrete streets between towers with lit windows.
    "city": (permacrete("#8c8f94", "#5d6066", "#a7aaaf", light="#ffd35c"),
             (walls("#5d6168", "#3fd0ff", "#3b3e44", glow="#3fd0ff")[0], tower_face), False, light(0, 1)),
    # Ilum's kyber caves.
    "crystal": (crystal("#232a3a", "#7fe3ff", "#e6fbff"), None, False, light(4, 0.5, [0.2, 0.45, 0.6])),
    # Dagobah's dim forest floor.
    "darkforest": (woods("#26301f", "#3d5a2a", "#56703a", roots="#1a1610"), None, False, light(0, 0.6)),
    # Tatooine's Dune Sea.
    "desert": (sand("#d8b47a", "#b8935a", "#8a6e46"), None, False, light()),
    "dunes": (sand("#e0bd82", "#a8834c", None, 2.0, 3), None, False, light()),
    # Naboo's meadows.
    "field": (grass("#5f9a3c", "#3f7a2a", "#9cd05a", ("#f2e46a", "#e88ad8")), None, False, light()),
    # Endor's forest floor.
    "forest": (woods("#3b4a26", "#5f7a33", "#7a5a32"), None, False, light(0, 0.42)),
    "hill": (grass("#6f8f45", "#4f6f30", "#9ab860", contour="#4a5e2c"), None, False, light(0, 0.25)),
    "hills": (grass("#7a8a4a", "#58693a", "#a2b26a", contour="#525c30"), None, False, light(0, 0.25)),
    # Hoth: blue glacier ice.
    "ice": (ice("#a9d4ea", "#6fa6c6", "#f2fbff"), None, False, light(0, 0.3)),
    "inside": (tiles("#6f7782", "#4d535c", "#8ec5d6"),
               walls("#565d67", "#8ec5d6", "#3d434b", light="#8ec5d6"), False, light(1, 1)),
    # Yavin 4's jungle.
    "jungle": (woods("#2f5a26", "#4f8a33", "#c8462e", roots="#22401b"), None, False, light(0, 0.6)),
    # Mustafar's rivers of lava.
    "lava": (lava("#2a1a16", "#e2561f", "#ffd25a"), None, True, light(0, 0.3, [1, 0.5, 0.16])),
    "lightforest": (woods("#5a7a36", "#7fa04a", "#c2a84a"), None, False, light(0, 0.3)),
    "marsh": (wet("#5d6b45", "#3e5a58", "#7f8f4a"), None, False, light(0, 0.2)),
    # A space station's deck, like the Ring of Kafrene.
    "metal": (grating("#4a5058", "#6b727b", "#2c3036", "#a0a7b0"),
              walls("#4f565e", "#e8b423", "#363b42", glow="#ff5a45", light="#3fd0ff"), False, light(1, 1)),
    "mire": (wet("#3f3426", "#2a2a1e", "#5a5030", bubbles="#7a7050"), None, False, light(0, 0.2)),
    "mountain": (rock("#7d7368", "#4e4740", "#a29686", boulders=1), None, False, light(0, 1)),
    "noswim": (water("#1f4f86", "#5f8fc6", deep="#173d6a"), None, True, light()),
    # What MudForge draws when it knows nothing: a plain durasteel floor.
    "notset": (permacrete("#5a5c60", "#3c3e42", "#6c6e72"),
               walls("#4a4c50", "#7a7c80", "#333539"), False, light(1, 1)),
    # Kamino's storm-grey ocean.
    "ocean": (water("#2f4a5e", "#8aa3b4", deep="#223747", sparkle="#cfdde6"), None, True, light()),
    "plateau": (rock("#a08660", "#76603f", "#c2a77c"), None, False, light(0, 0.25)),
    "river": (water("#3f7fb0", "#9cc8e6"), None, True, light()),
    "rock": (rock("#6e6a64", "#45423e", "#928d85", boulders=2), None, False, light(0, 1)),
    # The ruins of an old Jedi temple, moss in the cracks.
    "ruins": (slabs("#8a8578", "#5a564c", moss="#5f7a3a"),
              walls("#77736a", "#9a9585", "#55524a"), False, light(0, 1)),
    # Jakku's sandy scrub.
    "sandy": (sand("#c8a874", "#a8895a", "#7c766c", 0.8), None, False, light(0, 0.3)),
    "sewer": (channel("#3e443c", "#3f5a52", "#6a6a4a"),
              walls("#3a3f38", "#5a6450", "#2a2e28", light="#a8e86a"), False, light(2, 1)),
    # The dark side's own ground: Dathomir's mists.
    "shadow": (gloom("#231a2a", "#5a2a4a"), None, False, light(2, 0.6)),
    "stream": (water("#4f93b8", "#b6dcef"), None, True, light()),
    # Dagobah's bog.
    "swamp": (wet("#4a5530", "#2f4038", "#6f7a3a", bubbles="#8a9a5a"), None, False, light(0, 0.2)),
    "swim": (water("#3f9fb0", "#a8e0e6", sparkle="#f2ffff"), None, True, light()),
    "taiga": (woods("#4f6a52", "#6f8f72", "#dfe8e6"), None, False, light(0, 0.5)),
    # Kashyyyk: roots of the wroshyr trees.
    "thickforest": (woods("#3a3a1f", "#4f6a2a", "#6a4a2a", roots="#5a3e22"), None, False, light(0, 0.6)),
    # Mos Eisley: packed sand streets between domed adobe walls.
    "town": (adobe("#cfa874", "#a8834c", "#8a7a64"),
             (walls("#d8b88a", "#f0dcb8", "#a8895e")[0], adobe_face), False, light(0, 1)),
    # Hoth's snowfields.
    "tundra": (snow("#e9f1f6", "#b9cfe0", "#ffffff"), None, False, light(0, 0.25)),
    # Mining tunnels.
    "underground": (dirt("#4f4134", "#7a5a3a", "#6f6458"),
                    walls("#453a2f", "#e8b423", "#2e2620", light="#ffb347"), False, light(2, 1)),
    # Mon Cala's deeps.
    "underwater": (depths("#1f6a72", "#3f8a4a", "#bff0f0"), None, False, light(3)),
    # Korriban's red wastes.
    "wasteland": (sand("#9a5a3e", "#6e3a26", "#5a4a40", 0.6, 1), None, False, light(0, 0.2)),
    "water": (water("#2f6fa6", "#8cbfe6"), None, True, light()),
}

# LotJ's own places: what each is drawn as, and what MudForge's built-in
# tilesets would draw it as (the value LotJ would send in MudForge.Map.Terrains).
LOTJ_TERRAINS = {
    "spaceport": ("city", (permacrete("#9a9890", "#6b6962", "#b2b0a8", (landing_marks,)), None, False,
                           light())),
    "hangar": ("metal", (permacrete("#5f646b", "#3f4349", "#757a81", (hangar_marks,)),
                         walls("#4a4f56", "#e8b423", "#33373d", glow="#e8b423", light="#ff5a45"), False,
                         light(1, 1))),
    "cantina": ("inside", (cantina_floor, walls("#4a3020", "#e0963a", "#2d1c12", glow="#e0963a",
                                               light="#f2b45a"), False, light(1, 1))),
    "ship": ("metal", (ship_floor, walls("#b9b6ad", "#5f8fc6", "#8b8a84", glow="#3fd0ff", light="#ff5a45"),
                       False, light(1, 1))),
    "cockpit": ("metal", (cockpit_floor, walls("#3a3f47", "#3fd0ff", "#1b1e23", glow="#3fd0ff",
                                               light="#0b1020"), False, light(1, 1))),
    "space": ("air", (space("#05070d", ["#ffffff", "#bcd4ff", "#ffe6b0", "#ffb0a0"], "#2a1640"), None, False,
                      light(2))),
    "academy": ("metal", (academy_floor, walls("#cfd6de", "#3a7bd5", "#9aa5b1", glow="#3a7bd5",
                                               light="#3a7bd5"), False, light(1, 1))),
}

# DATA-02 game data (docs/data-request/schema.md): a room's `sector`, its
# area's `theme` and the room's `services`, each mapped to one of our tiles.
# Every terrain name is also a sector of its own; SMAUG's sector names follow.
SECTORS = {
    "water_swim": "swim", "water_noswim": "noswim", "oceanfloor": "underwater", "dunno": "notset",
    "unknown": "notset", "hill": "hill", "mountains": "mountain", "plains": "field", "glacier": "ice",
    "snow": "tundra", "volcanic": "lava", "space": "space",
}
THEMES = {
    "city": "city", "spaceport": "spaceport", "cantina": "cantina", "jungle": "jungle", "desert": "desert",
    "swamp": "swamp", "ice": "ice", "forest": "forest", "mountains": "mountain", "underground": "underground",
    "station": "metal", "ship": "ship", "ruins": "ruins", "academy": "academy", "hangar": "hangar",
    "space": "space", "town": "town", "ocean": "ocean", "cave": "cave", "sewer": "sewer",
}
SERVICES = {
    "shop": "shop", "bank": "bank", "workshop": "workshop", "hotel": "hotel", "garage": "hangar",
    "shipyard": "hangar", "hangar": "hangar", "hospital": "bacta", "bacta": "bacta", "library": "library",
    "locker": "locker", "cantina": "cantina", "spaceport": "spaceport", "academy": "academy",
}
# A theme dresses only rooms of its own kind: a cantina's indoor rooms become
# cantina floor, but the desert outside a spaceport stays desert.
FAMILIES = [
    {"inside", "building", "metal", "notset", "cantina", "ship", "cockpit", "academy", "hangar"},
    {"city", "town", "spaceport"},
]


def pick_terrain(pack, sector, theme):
    """The terrain to draw for a room: its sector, dressed by its area's theme."""
    lotj = pack["lotj"]
    by_sector = lotj["sectors"].get((sector or "").strip().lower())
    by_theme = lotj["themes"].get((theme or "").strip().lower())
    if by_theme and (by_sector is None or by_sector == by_theme
                     or any(by_sector in f and by_theme in f for f in FAMILIES)):
        return by_theme
    return by_sector or pack["fallback"]


# Place markers: hand-drawn 16 x 16 signboards, for a room's amenity (LotJ HELP 8
# room tags HOTEL, Bacta, LIBRARY, WORKSHOP, LOCKER, BANK) and the places the
# deck shows. A dark holo plate, a phosphor rim (the deck's neutral console),
# and the sign in its own colours.
PLATE = [
    "..############..",
    ".#............#.",
    "#..............#",
    "#..............#",
    "#..............#",
    "#..............#",
    "#..............#",
    "#..............#",
    "#..............#",
    "#..............#",
    "#..............#",
    "#..............#",
    "#..............#",
    "#..............#",
    ".#............#.",
    "..############..",
]

ICONS = {
    "hotel": ("Hotel", {"w": "#e9edf2", "b": "#5f8fc6", "f": "#8a6e46"}, [
        "..........",
        "..........",
        "w.........",
        "ww........",
        "wwbbbbbbbb",
        "wwbbbbbbbb",
        "ffffffffff",
        "f........f",
        "..........",
        "..........",
    ]),
    "bank": ("Bank", {"g": "#e8c13a", "d": "#a8862a", "h": "#fff2b0"}, [
        "..........",
        "...hggh...",
        "...gddg...",
        ".hggghggh.",
        ".gddggddg.",
        "hggghggghg",
        "gddggddggd",
        "dddddddddd",
        "..........",
        "..........",
    ]),
    "bacta": ("Bacta tank", {"m": "#a0a7b0", "c": "#3fd0ff", "o": "#e6fbff", "d": "#1f8fb0"}, [
        "..mmmmmm..",
        "..mccccm..",
        "..mcoccm..",
        "..mccccm..",
        "..mccocm..",
        "..mdcccm..",
        "..mccdcm..",
        "..mddddm..",
        ".mmmmmmmm.",
        "..........",
    ]),
    "library": ("Library", {"r": "#c83a22", "y": "#e8c13a", "c": "#3fd0ff", "s": "#8a8f96"}, [
        "..........",
        "....yy....",
        "...yrry...",
        "..yrccry..",
        "..yrccry..",
        "...yrry...",
        "....yy....",
        "..........",
        "ssssssssss",
        "..........",
    ]),
    "workshop": ("Workshop", {"s": "#c9ccd1", "d": "#6b7178"}, [
        "......ss..",
        ".....s..s.",
        ".....s.ss.",
        "....sss...",
        "...sds....",
        "..sds.....",
        ".sds......",
        "sds.......",
        "ss........",
        "..........",
    ]),
    "locker": ("Locker", {"g": "#6b727b", "d": "#3a3f47", "y": "#e8c13a"}, [
        ".gggggggg.",
        ".gddddddg.",
        ".gdgggggg.",
        ".gddddddg.",
        ".gdgggggg.",
        ".gddddydg.",
        ".gddddddg.",
        ".gdgggggg.",
        ".gggggggg.",
        "..........",
    ]),
    "shop": ("Shop", {"b": "#a8754a", "d": "#6e4a2c", "y": "#e8b423"}, [
        "..........",
        ".bbbbbbbb.",
        ".bddddddb.",
        ".bdyyyydb.",
        ".bbbbbbbb.",
        ".bddddddb.",
        ".bdbbbbdb.",
        ".bbbbbbbb.",
        "..........",
        "..........",
    ]),
    "cantina": ("Cantina", {"g": "#c9e6f2", "a": "#e0963a", "h": "#fff0c8"}, [
        "..g....g..",
        "..ghhhhg..",
        "..gaaaag..",
        "..gaaaag..",
        "...gaag...",
        "....gg....",
        "....gg....",
        "...gggg...",
        "..........",
        "..........",
    ]),
    "hangar": ("Hangar", {"h": "#d9dde2", "d": "#8a8f96", "e": "#3fd0ff"}, [
        "....hh....",
        "....hh....",
        "...hhhh...",
        "...hddh...",
        "..hhddhh..",
        ".hhhhhhhh.",
        "hhh.hh.hhh",
        "....hh....",
        "...e..e...",
        "..........",
    ]),
    "spaceport": ("Spaceport", {"y": "#e8c13a", "g": "#9a9890", "w": "#e9edf2"}, [
        "..yyyyyy..",
        ".yggggggy.",
        "yggwggwggy",
        "yggwggwggy",
        "yggwwwwggy",
        "yggwggwggy",
        "yggwggwggy",
        ".yggggggy.",
        "..yyyyyy..",
        "..........",
    ]),
    "academy": ("Newbie Academy", {"b": "#3a7bd5", "w": "#e3e8ee"}, [
        "....ww....",
        "....ww....",
        "...wbbw...",
        "wwwwbbwwww",
        ".wwbbbbww.",
        "..wbbbbw..",
        "..wwbbww..",
        ".ww....ww.",
        "w........w",
        "..........",
    ]),
}


def place_tile(name):
    label, palette, rows = ICONS[name]
    t = Tile()
    t.ascii(PLATE, {"#": rgb("#a8e86a")})
    t.rect(2, 1, 12, 14, rgb("#0d140a"))
    t.rect(1, 2, 14, 12, rgb("#0d140a"))
    t.ascii(rows, {k: rgb(v) for k, v in palette.items()}, 3, 4)
    return t


# --- the pack ----------------------------------------------------------------

def all_terrains():
    rows = [(name,) + spec for name, spec in sorted(TERRAINS.items())]
    rows += [(name,) + spec for name, (_, spec) in sorted(LOTJ_TERRAINS.items())]
    return rows


def build_pack():
    """pack.json, in the shape of MudForge's built-in tilesets plus a "lotj" block."""
    index = 0
    terrains = {}
    for name, _paint, wall, liquid, lit in all_terrains():
        entry = {"floor": [index, FLOORS], "liquid": liquid, "light": lit}
        index += FLOORS
        if wall:
            entry["top"] = [index, WALLS]
            entry["front"] = [index + WALLS, WALLS]
            index += 2 * WALLS
        terrains[name] = entry
    places = {}
    for name in sorted(ICONS):
        places[name] = {"tile": index, "label": ICONS[name][0]}
        index += 1
    return {
        "format": 1,
        "id": "lotj",
        "name": "Legends of the Jedi",
        "tiles": {"image": "tiles.png", "columns": COLUMNS, "count": index},
        "fallback": "notset",
        "terrains": terrains,
        "lotj": {
            "terrains": {name: base for name, (base, _) in sorted(LOTJ_TERRAINS.items())},
            "places": places,
            "sectors": dict(sorted({**{n: n for n in terrains}, **SECTORS}.items())),
            "themes": dict(sorted(THEMES.items())),
            "services": dict(sorted(SERVICES.items())),
            "source": "Drawn by scripts/map/sw_tileset.py: code-drawn pixel art, no AI image generation.",
        },
    }


def render_sheet(pack):
    count = pack["tiles"]["count"]
    rows = -(-count // COLUMNS)
    sheet = Image.new("RGBA", (COLUMNS * SIZE, rows * SIZE))

    def put(index, tile):
        sheet.paste(tile.image(), ((index % COLUMNS) * SIZE, (index // COLUMNS) * SIZE))

    for name, paint, wall, _liquid, _light in all_terrains():
        entry = pack["terrains"][name]
        for v in range(FLOORS):
            put(entry["floor"][0] + v, paint(random.Random("%s:floor:%d" % (name, v)), v))
        if wall:
            top, front = wall
            for v in range(WALLS):
                put(entry["top"][0] + v, top(random.Random("%s:top:%d" % (name, v)), v))
                put(entry["front"][0] + v, front(random.Random("%s:front:%d" % (name, v)), v))
    for name, place in pack["lotj"]["places"].items():
        put(place["tile"], place_tile(name))
    return sheet


# --- the preview page ----------------------------------------------------------

def tile_css(index, scale):
    x, y = (index % COLUMNS) * SIZE * scale, (index // COLUMNS) * SIZE * scale
    return "background-position:-%dpx -%dpx" % (x, y)


def tile_span(index, title, scale=4):
    return '<span class="t s%d" title="%s" style="%s"></span>' % (
        scale, html.escape(title), tile_css(index, scale))


SAMPLE = [  # a street of Mos Eisley meeting a spaceport, a cantina and the Dune Sea
    "DDDDDDDDDDDDDDDD",
    "DTTTTTTDDPPPPPPD",
    "DTccccTDDPPPPPPD",
    "DTccccTttPPPPPPD",
    "DTTTTTTttPPPPPPD",
    "DttttttttPPPPPPD",
    "DDDDDDDttDDDDDDD",
    "DDDDDDDDDDDDDDDD",
]
SAMPLE_KEYS = {"D": ("desert", "floor"), "T": ("town", "top"), "c": ("cantina", "floor"),
               "t": ("town", "floor"), "P": ("spaceport", "floor")}


def sample_map(pack):
    cells = []
    for j, row in enumerate(SAMPLE):
        for i, ch in enumerate(row):
            name, key = SAMPLE_KEYS[ch]
            first, count = pack["terrains"][name][key]
            pick = (i * i * 7 + j * 13 + i * j) % 5  # mostly the plain floor, now and then another
            cells.append(tile_span(first + min({3: 1, 4: 2}.get(pick, 0), count - 1), name, 2))
    return '<div class="sample" style="grid-template-columns:repeat(%d,32px)">%s</div>' % (
        len(SAMPLE[0]), "".join(cells))


def card(pack, name):
    entry = pack["terrains"][name]
    parts = [tile_span(i, "%s floor %d" % (name, i - entry["floor"][0] + 1))
             for i in range(entry["floor"][0], entry["floor"][0] + entry["floor"][1])]
    for key in ("top", "front"):
        if key in entry:
            parts += [tile_span(i, "%s wall %s" % (name, key))
                      for i in range(entry[key][0], entry[key][0] + entry[key][1])]
    base = pack["lotj"]["terrains"].get(name)
    note = " &rarr; MudForge <b>%s</b>" % base if base else ""
    walls_note = " &middot; walls" if "top" in entry else ""
    liquid = " &middot; liquid" if entry["liquid"] else ""
    return ('<figure data-terrain="%s"><div class="tiles">%s</div><figcaption><b>%s</b>%s'
            '<small>%s%s</small></figcaption></figure>') % (
        name, "".join(parts), name, note, walls_note, liquid)


def preview_html(pack):
    mudforge = [n for n in sorted(pack["terrains"]) if n not in pack["lotj"]["terrains"]]
    lotj = sorted(pack["lotj"]["terrains"])
    places = "".join(
        '<figure data-place="%s"><div class="tiles">%s</div><figcaption><b>%s</b><small>%s</small>'
        '</figcaption></figure>' % (name, tile_span(p["tile"], p["label"]), name, html.escape(p["label"]))
        for name, p in sorted(pack["lotj"]["places"].items()))
    rows = -(-pack["tiles"]["count"] // COLUMNS)
    return """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>LotJ map tileset (MAP-05)</title>
<style>
body{margin:0;padding:24px;background:#070a05;color:#a8e86a;font:13px "Share Tech Mono",Consolas,monospace}
h1,h2{color:#d8ffa8;letter-spacing:2px;font-weight:normal;text-transform:uppercase}
h1{font-size:20px}h2{font-size:15px;border-bottom:1px solid #3f5a2a;padding-bottom:4px;margin-top:28px}
p{color:#6f9a4a;max-width:900px}
.grid{display:flex;flex-wrap:wrap;gap:10px}
figure{margin:0;padding:8px;background:#0d140a;border:1px solid #3f5a2a;border-radius:6px}
figcaption{margin-top:6px}figcaption small{display:block;color:#6f9a4a}
.tiles{display:flex;gap:4px}
.t{display:inline-block;background-image:url(tiles.png);image-rendering:pixelated}
.s4{width:64px;height:64px;background-size:%dpx %dpx}
.s2{width:32px;height:32px;background-size:%dpx %dpx}
.sample{display:grid;gap:0;border:1px solid #3f5a2a;width:max-content}
.sheet{image-rendering:pixelated;width:%dpx;border:1px solid #3f5a2a;background:#000}
</style>
</head>
<body>
<h1>Legends of the Jedi &middot; map tileset</h1>
<p>Star Wars ground tiles in the format of MudForge's Graphical RPG tilesets: 16 &times; 16 tiles on a
32-column sheet, three floors per terrain, and the top and face of the walls of roofed and walled
terrains. Every MudForge terrain name has a drawing, plus LotJ's own places. Drawn by
<code>scripts/map/sw_tileset.py</code>: code-drawn pixel art and hand-drawn icons. No AI image generation,
and no pixels of MudForge's own art.</p>
<h2>A sample: Mos Eisley, a cantina and a spaceport</h2>
%s
<h2>MudForge terrains (%d)</h2>
<div class="grid">%s</div>
<h2>LotJ places (%d)</h2>
<p>LotJ's own terrains, and the MudForge terrain its built-in tilesets would draw each as.</p>
<div class="grid">%s</div>
<h2>Place signs (%d)</h2>
<p>Room tags (LotJ HELP 8: hotel, bacta, library, workshop, locker, bank) and the deck's places.</p>
<div class="grid">%s</div>
<h2>The sheet (tiles.png, %d tiles)</h2>
<img class="sheet" src="tiles.png" alt="The whole tile sheet">
</body>
</html>
""" % (COLUMNS * SIZE * 4, rows * SIZE * 4, COLUMNS * SIZE * 2, rows * SIZE * 2, COLUMNS * SIZE * 2,
       sample_map(pack), len(mudforge), "".join(card(pack, n) for n in mudforge),
       len(lotj), "".join(card(pack, n) for n in lotj),
       len(pack["lotj"]["places"]), places, pack["tiles"]["count"])


# --- files -------------------------------------------------------------------

def outputs():
    pack = build_pack()
    return pack, json.dumps(pack, indent=2, sort_keys=True) + "\n", render_sheet(pack), preview_html(pack)


def write(out=OUT):
    out.mkdir(parents=True, exist_ok=True)
    _pack, text, sheet, page = outputs()
    (out / "pack.json").write_text(text, encoding="utf-8", newline="\n")
    sheet.save(out / "tiles.png", optimize=True)
    (out / "preview.html").write_text(page, encoding="utf-8", newline="\n")


def stale(out=OUT):
    """The names of the files in out that differ from a fresh render."""
    _pack, text, sheet, page = outputs()
    bad = []
    path = out / "pack.json"
    if not path.exists() or path.read_text(encoding="utf-8") != text:
        bad.append("pack.json")
    path = out / "preview.html"
    if not path.exists() or path.read_text(encoding="utf-8") != page:
        bad.append("preview.html")
    path = out / "tiles.png"
    if not path.exists():
        bad.append("tiles.png")
    else:
        with Image.open(path) as img:
            if img.convert("RGBA").tobytes() != sheet.tobytes() or img.size != sheet.size:
                bad.append("tiles.png")
    return sorted(bad)


def main(argv):
    if "--check" in argv:
        bad = stale()
        if bad:
            print("out of date: %s (run python scripts/map/sw_tileset.py)" % ", ".join(bad))
            return 1
        print("assets/map-art/lotj is current")
        return 0
    write()
    print("wrote %s" % OUT.relative_to(ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
