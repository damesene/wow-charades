#!/usr/bin/env python3
"""Draws the textures of the ring wheel (Textures/ring-*.tga).

Each texture covers 128 x 128 UI units at scale 1, in RES pixels per unit (256 x 256 pixels), so
it stays sharp when the wheel size on the General page enlarges it (up to 150 %) or the game's
UI scale does. A sector texture shows one
sector of the ring pointing up, centred on the middle of the sector; the wheel turns it into
place with texture coordinates (WheelRing.lua). Everything stays inside the circle the square
encloses, so a turned texture never shows its corners. The geometry must match WheelRing.lua.

Run from the repository: python3 tools/ring_textures.py
"""

import math
import os
import struct

SIZE = 128  # UI units the texture covers at scale 1 (WheelRing.lua TEXTURE_SIZE)
RES = 2  # pixels per UI unit
PX = SIZE * RES  # pixels along each side
HUB_R = 50
INNER_R1, INNER_R2, INNER_SLOT = 54, 128, 30
# Items stand in arcs of up to 8, one arc further out for each 8 more. The first arc gives each
# item 16.5 degrees; further out an item is as wide along its arc as there, so it takes fewer.
BAND_R1, BAND_DEPTH, BAND_GAP, BANDS = 132, 62, 4, 3
FIRST_SLOT = 16.5


def band_middle(band):
    return BAND_R1 + band * (BAND_DEPTH + BAND_GAP) + BAND_DEPTH / 2


BAND_SLOTS = tuple(FIRST_SLOT * band_middle(0) / band_middle(band) for band in range(BANDS))
GAP = 1  # half the space between two sectors, in UI units
STRIPE = 3  # the accent along the outer edge of an active sector (Modern)
INSET = 4  # where the thin inner line of a framed sector runs
METAL = 6  # width of the metal frame (Blizzard)
# The mark of a category that opens further (inner ring only): a short bar along the middle of
# the outer edge, inside the sector, in the room the label never takes
LIP_FROM, LIP_TO, LIP_HALF = 0.6, 2.6, 6  # from the outer edge inwards; half its length
# ...and a larger one (lip2) for themes whose frame would hide the small one (Blizzard's metal)
LIP2_TO, LIP2_HALF = 4.6, 10


def metal_profile(t):
    """Brightness across the metal frame, t from its outer edge (0) to its inner edge (1): a dark
    rim, a bright bevel, the body falling off inwards and a dark inner rim, like the game's
    gilded frames, the same whichever way the sector turns."""
    rim = smooth(0.0, 0.16, t) * (1 - smooth(0.80, 1.0, t))
    body = 0.55 + 0.45 * math.exp(-((t - 0.32) / 0.16) ** 2) - 0.25 * smooth(0.4, 0.85, t)
    return 0.12 + (body - 0.12) * rim


def smooth(edge0, edge1, x):
    t = clamp((x - edge0) / (edge1 - edge0))
    return t * t * (3 - 2 * t)


def noise(x, y, seed=7):
    """Smooth value noise in 0..1, the same on every run"""
    def hashed(ix, iy):
        n = (ix * 374761393 + iy * 668265263 + seed * 2147483647) & 0xffffffff
        n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
        return (n & 0xffff) / 0xffff
    total, amplitude, frequency, norm = 0, 1, 1 / 6, 0
    for _ in range(3):
        fx, fy = x * frequency, y * frequency
        ix, iy = math.floor(fx), math.floor(fy)
        tx, ty = smooth(0, 1, fx - ix), smooth(0, 1, fy - iy)
        a = hashed(ix, iy) * (1 - tx) + hashed(ix + 1, iy) * tx
        b = hashed(ix, iy + 1) * (1 - tx) + hashed(ix + 1, iy + 1) * tx
        total += (a * (1 - ty) + b * ty) * amplitude
        norm += amplitude
        amplitude *= 0.5
        frequency *= 2.2
    return total / norm


def cap(dx, dy, size=4.6):
    """Alpha and brightness of a diamond cap on a corner: lit on one facet, dark on the other"""
    d = abs(dx) + abs(dy)
    alpha = clamp(size - d + 0.5)
    rim = clamp(d - size + 1.4)
    facet = 0.95 if dy > -dx * 0.3 else 0.45
    return alpha, facet * (1 - 0.75 * rim) + 0.08


OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")


def clamp(value):
    return 0.0 if value < 0 else 1.0 if value > 1 else value


def write_tga(name, alpha, shade=None):
    """Pixels with the given alpha (rows top to bottom), white or grey by shade (0..1), 32-bit
    uncompressed."""
    # Rows bottom to top (the TGA default), so no client depends on the origin flag
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, PX, PX, 32, 8)
    body = bytearray()
    for y, row in enumerate(reversed(alpha)):
        for x, value in enumerate(row):
            grey = 255 if shade is None else int(round(clamp(shade[PX - 1 - y][x]) * 255))
            body += bytes((grey, grey, grey, int(round(clamp(value) * 255))))
    with open(os.path.join(OUT, name), "wb") as handle:
        handle.write(header + bytes(body))


def sector_distance(r1, r2, slot, x, y):
    """Signed distance into the sector (positive inside), for a point relative to the middle of
    the texture, with the wheel's centre below it."""
    middle = (r1 + r2) / 2
    wx, wy = x, y + middle
    r = math.hypot(wx, wy)
    angle = math.atan2(wx, wy)  # from straight up, clockwise
    half = math.radians(slot / 2)
    sides = min(r * math.sin(half - angle), r * math.sin(half + angle)) - GAP
    return min(r - r1, r2 - r, sides), r2 - r


SUB = 2  # samples per pixel along each side (4 per UI unit), so turned textures stay smooth


def pixels(fn):
    """fn(x, y) for every pixel, averaged over SUB x SUB samples. fn returns an alpha, or
    (alpha, brightness), whose brightness is averaged by alpha."""
    rows = []
    for py in range(PX):
        row = []
        for px in range(PX):
            alpha, light, pair = 0.0, 0.0, False
            for sy in range(SUB):
                for sx in range(SUB):
                    x = (px + (sx + 0.5) / SUB) / RES - SIZE / 2
                    y = SIZE / 2 - (py + (sy + 0.5) / SUB) / RES
                    value = fn(x, y)
                    if isinstance(value, tuple):
                        pair = True
                        alpha += value[0]
                        light += value[0] * value[1]
                    else:
                        alpha += value
            count = SUB * SUB
            if pair:
                row.append((alpha / count, light / alpha if alpha > 0 else 0))
            else:
                row.append(alpha / count)
        rows.append(row)
    return rows


def sector_set(prefix, r1, r2, slot):
    def fill(x, y):
        d, _ = sector_distance(r1, r2, slot, x, y)
        return clamp(d + 0.5)

    def line(width):
        def draw(x, y):
            d, _ = sector_distance(r1, r2, slot, x, y)
            return clamp(d + 0.5) - clamp(d - width + 0.5)
        return draw

    def stripe(x, y):
        d, outer = sector_distance(r1, r2, slot, x, y)
        return clamp(min(d, STRIPE - outer) + 0.5)

    def inset(x, y):
        d, _ = sector_distance(r1, r2, slot, x, y)
        return clamp(d - INSET + 0.5) - clamp(d - INSET - 1 + 0.5)

    def shade(x, y):
        # Light towards the outer edge, none at the inner one: a soft sheen on the fill
        d, outer = sector_distance(r1, r2, slot, x, y)
        return clamp(d + 0.5) * (1 - outer / (r2 - r1)) ** 2

    write_tga(prefix + "-fill.tga", pixels(fill))
    write_tga(prefix + "-line.tga", pixels(line(1)))
    write_tga(prefix + "-line2.tga", pixels(line(2)))
    write_tga(prefix + "-stripe.tga", pixels(stripe))
    write_tga(prefix + "-inset.tga", pixels(inset))
    write_tga(prefix + "-shade.tga", pixels(shade))

    # The metal frame and the diamond caps on its four corners
    middle = (r1 + r2) / 2
    half = math.radians(slot / 2)
    corners = []
    for radius in (r1 + 2.6, r2 - 2.6):
        offset = math.asin((2.6 + GAP) / radius)
        for side in (-1, 1):
            a = side * (half - offset)
            corners.append((radius * math.sin(a), radius * math.cos(a) - middle))

    def metal(x, y):
        d, _ = sector_distance(r1, r2, slot, x, y)
        alpha = clamp(d + 0.5) - clamp(d - METAL + 0.5)
        light = metal_profile(clamp(d / METAL))
        for cx, cy in corners:
            sa, sl = cap(x - cx, y - cy)
            if sa > 0:
                light = light * (1 - sa) + sl * sa
                alpha = max(alpha, sa)
        return alpha, light

    def glow(x, y):
        # Light along the inside of the edge, fading towards the middle
        d, _ = sector_distance(r1, r2, slot, x, y)
        return clamp(d + 0.5) * (1 - smooth(0, 11, d)) ** 1.6

    def shadow(x, y):
        # A soft dark halo around the sector (and under it)
        d, _ = sector_distance(r1, r2, slot, x, y)
        return 0.85 * smooth(-6, 1.5, d)

    def grain(x, y):
        d, _ = sector_distance(r1, r2, slot, x, y)
        return clamp(d + 0.5) * noise(x + 300, y + 300)

    write_tga(prefix + "-glow.tga", pixels(glow))
    write_tga(prefix + "-shadow.tga", pixels(shadow))
    write_tga(prefix + "-grain.tga", pixels(grain))

    rows = pixels(metal)
    write_tga(prefix + "-metal.tga", [[a for a, _ in row] for row in rows], [[l for _, l in row] for row in rows])


def lip_set(prefix, r1, r2):
    middle = (r1 + r2) / 2

    def bar(to, half):
        def draw(x, y):
            wx, wy = x, y + middle
            r = math.hypot(wx, wy)
            along = abs(r * math.atan2(wx, wy))
            outer = r2 - r
            return clamp(min(outer - LIP_FROM, to - outer, half - along) + 0.5)
        return draw

    write_tga(prefix + "-lip.tga", pixels(bar(LIP_TO, LIP_HALF)))
    write_tga(prefix + "-lip2.tga", pixels(bar(LIP2_TO, LIP2_HALF)))


def hub_set():
    def distance(x, y):
        return HUB_R - math.hypot(x, y)

    write_tga("ring-hub-fill.tga", pixels(lambda x, y: clamp(distance(x, y) + 0.5)))
    write_tga("ring-hub-line.tga", pixels(lambda x, y: clamp(distance(x, y) + 0.5) - clamp(distance(x, y) - 1 + 0.5)))
    write_tga("ring-hub-line2.tga", pixels(lambda x, y: clamp(distance(x, y) + 0.5) - clamp(distance(x, y) - 2 + 0.5)))
    write_tga("ring-hub-inset.tga", pixels(lambda x, y: clamp(distance(x, y) - INSET + 0.5) - clamp(distance(x, y) - INSET - 1 + 0.5)))

    def hub_metal(x, y):
        d = distance(x, y)
        width = METAL + 2
        alpha = clamp(d + 0.5) - clamp(d - width + 0.5)
        light = metal_profile(clamp(d / width))
        for a in range(0, 360, 90):
            cx = math.sin(math.radians(a)) * (HUB_R - width / 2)
            cy = math.cos(math.radians(a)) * (HUB_R - width / 2)
            sa, sl = cap(x - cx, y - cy, 6)
            if sa > 0:
                light = light * (1 - sa) + sl * sa
                alpha = max(alpha, sa)
        return alpha, light

    # The hub is never turned: a soft sheen from above, darker below
    write_tga("ring-hub-shade.tga", pixels(lambda x, y: clamp(distance(x, y) - 3 + 0.5) * clamp((y + HUB_R * 0.2) / (HUB_R * 1.1)) ** 1.8 * 0.9))
    write_tga("ring-hub-shadow.tga", pixels(lambda x, y: 0.85 * smooth(-7, 1.5, distance(x, y))))

    rows = pixels(hub_metal)
    write_tga("ring-hub-metal.tga", [[a for a, _ in row] for row in rows], [[l for _, l in row] for row in rows])


def main():
    os.makedirs(OUT, exist_ok=True)
    sector_set("ring-inner", INNER_R1, INNER_R2, INNER_SLOT)
    lip_set("ring-inner", INNER_R1, INNER_R2)
    for band in range(BANDS):
        r1 = BAND_R1 + band * (BAND_DEPTH + BAND_GAP)
        sector_set("ring-band%d" % (band + 1), r1, r1 + BAND_DEPTH, BAND_SLOTS[band])
    hub_set()


if __name__ == "__main__":
    main()
