#!/usr/bin/env python3
"""Draws the textures of the ring wheel (Textures/ring-*.tga) and writes their sizes to
RingTextures.lua.

A sector texture shows one sector of the ring pointing up; the wheel puts its centre on the
sector's axis and turns it into place with texture coordinates (WheelRing.lua). Everything stays
inside the circle the square encloses, so a turned texture never shows its corners. The usual
sectors (12 categories, the items' arcs) cover 128 x 128 UI units at scale 1, centred on the
middle of the sector. A wider sector (fewer places around the ring: 2 to 11 categories, 2 to 24
items around the whole circle of the gamepad wheel) gets a square of 256 or 512 units, centred
where the sector needs the smallest one. RES pixels per unit (256 x 256 pixels for 128 units)
keep them sharp when the wheel size on the General page enlarges them (up to 150 %) or the
game's UI scale does. The geometry must match WheelRing.lua.

Run from the repository: python3 tools/ring_textures.py
"""

import math
import multiprocessing
import os
import struct

SIZE = 128  # UI units the usual texture covers at scale 1
RES = 2  # pixels per UI unit
HUB_R = 50
INNER_R1, INNER_R2, INNER_SLOTS = 54, 128, 12
# Items stand in arcs of up to 8, one arc further out for each 8 more. The first arc gives each
# item 16.5 degrees; further out an item is as wide along its arc as there, so it takes fewer.
BAND_R1, BAND_DEPTH, BAND_GAP, BANDS = 132, 62, 4, 3
FIRST_SLOT = 16.5
# Places around the ring: categories 2..12, items around the whole circle 2..24
MIN_PLACES, MAX_CATEGORIES, MAX_ITEMS = 2, 12, 24


def band_radii(band):
    """Inner and outer radius of arc band (0 based)"""
    r1 = BAND_R1 + band * (BAND_DEPTH + BAND_GAP)
    return r1, r1 + BAND_DEPTH


def band_middle(band):
    r1, r2 = band_radii(band)
    return (r1 + r2) / 2


BAND_SLOTS = tuple(FIRST_SLOT * band_middle(0) / band_middle(band) for band in range(BANDS))
GAP = 1  # half the space between two sectors, in UI units
STRIPE = 3  # the accent along the outer edge of an active sector (Modern)
INSET = 4  # where the thin inner line of a framed sector runs
METAL = 6  # width of the metal frame (Blizzard)
SHADOW = 6  # how far the shadow reaches out of a sector
# The mark of a category that opens further (inner ring only): a short bar along the middle of
# the outer edge, inside the sector, in the room the label never takes
LIP_FROM, LIP_TO, LIP_HALF = 0.6, 2.6, 6  # from the outer edge inwards; half its length
# ...and a larger one (lip2) for themes whose frame would hide the small one (Blizzard's metal)
LIP2_TO, LIP2_HALF = 4.6, 10
SECTOR_LAYERS = ("shadow", "fill", "grain", "shade", "line", "line2", "inset", "metal", "stripe", "glow")


def circle_band(places):
    """The arc (0 based) the gamepad's circle of this many places uses: the first one whose
    items' width fits that many times around (WheelRing.lua R.CircleBand)"""
    for band in range(BANDS):
        if places <= math.floor(360 / BAND_SLOTS[band]):
            return band
    return BANDS - 1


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
LUA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "RingTextures.lua")


def clamp(value):
    return 0.0 if value < 0 else 1.0 if value > 1 else value


def compressed(name):
    """Whether a texture is run-length encoded: those of other numbers of places than the usual
    ring's (ring-inner<places>, ring-circle<places>: many, large and mostly empty). The usual
    ring's textures (12 places, the arcs, the hub) stay uncompressed."""
    return name.startswith("ring-circle") or (name.startswith("ring-inner") and name[len("ring-inner")].isdigit())


def write_tga(name, alpha, shade=None):
    """Pixels with the given alpha (rows top to bottom), white or grey by shade (0..1), 32-bit;
    run-length encoded (TGA type 10) when compressed(name): runs of the same pixel take 5 bytes
    instead of 4 each."""
    px = len(alpha)
    rle = compressed(name)
    # Rows bottom to top (the TGA default), so no client depends on the origin flag
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 10 if rle else 2, 0, 0, 0, 0, 0, px, px, 32, 8)
    body = bytearray()
    for y, row in enumerate(reversed(alpha)):
        shades = None if shade is None else shade[px - 1 - y]
        pixels_ = []
        for x, value in enumerate(row):
            grey = 255 if shades is None else int(round(clamp(shades[x]) * 255))
            pixels_.append(bytes((grey, grey, grey, int(round(clamp(value) * 255)))))
        if not rle:
            for pixel in pixels_:
                body += pixel
            continue
        # Packets stay within a row: a run of up to 128 equal pixels, or up to 128 others
        x = 0
        while x < px:
            run = 1
            while x + run < px and run < 128 and pixels_[x + run] == pixels_[x]:
                run += 1
            if run > 1:
                body.append(0x80 | (run - 1))
                body += pixels_[x]
                x += run
                continue
            raw = 1
            while x + raw < px and raw < 128 and not (x + raw + 1 < px and pixels_[x + raw] == pixels_[x + raw + 1]):
                raw += 1
            body.append(raw - 1)
            for pixel in pixels_[x:x + raw]:
                body += pixel
            x += raw
    with open(os.path.join(OUT, name), "wb") as handle:
        handle.write(header + bytes(body))


SUB = 2  # samples per pixel along each side (4 per UI unit), so turned textures stay smooth


def pixels(fn, px=SIZE * RES):
    """fn(x, y) for every pixel of a square of px pixels (x, y in UI units from its middle),
    averaged over SUB x SUB samples. fn returns an alpha, or (alpha, brightness), whose
    brightness is averaged by alpha."""
    size = px / RES
    rows = []
    for py in range(px):
        row = []
        for qx in range(px):
            alpha, light, pair = 0.0, 0.0, False
            for sy in range(SUB):
                for sx in range(SUB):
                    x = (qx + (sx + 0.5) / SUB) / RES - size / 2
                    y = size / 2 - (py + (sy + 0.5) / SUB) / RES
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


def outline(r1, r2, slot):
    """Points along the edge of a sector pointing up (x right, y up, the wheel's centre at 0, 0)"""
    half = math.radians(slot / 2)
    points = []
    for i in range(65):
        a = -half + 2 * half * i / 64
        for r in (r1, r2):
            points.append((r * math.sin(a), r * math.cos(a)))
    return points


def reach(points, centre):
    return max(math.hypot(x, y - centre) for x, y in points)


def placement(r1, r2, slot):
    """The texture of a sector: its size in UI units (a power of two times 128) and how far from
    the wheel's centre its middle is. The sector with its shadow stays inside the circle the
    square encloses. Its middle on the sector's middle when that fits (the usual sectors), else
    where the square can be the smallest."""
    points = outline(r1, r2, slot)
    margin = SHADOW + 1.5
    middle = (r1 + r2) / 2
    # The farthest point is a convex function of the centre: search its smallest
    low, high = -r2, r2
    for _ in range(100):
        a, b = low + (high - low) / 3, high - (high - low) / 3
        if reach(points, a) < reach(points, b):
            high = b
        else:
            low = a
    best = round((low + high) / 2, 2)
    size = SIZE
    while True:
        if reach(points, middle) + margin <= size / 2:
            return size, middle
        if reach(points, best) + margin <= size / 2:
            return size, best
        size *= 2


def sector_set(job):
    """Every layer of one sector texture: prefix, the sector (radii, degrees), the texture's size
    and middle; lip: also the two bars of a category that opens further"""
    prefix, r1, r2, slot, size, centre, lip = job
    px = int(size * RES)
    half = math.radians(slot / 2)
    depth = r2 - r1
    # The metal frame's diamond caps on its four corners
    corners = []
    for radius in (r1 + 2.6, r2 - 2.6):
        offset = math.asin((2.6 + GAP) / radius)
        for side in (-1, 1):
            a = side * (half - offset)
            corners.append((radius * math.sin(a), radius * math.cos(a) - centre))

    names = SECTOR_LAYERS + (("lip", "lip2") if lip else ())
    rows = {name: [] for name in names}
    light_rows = []
    count = SUB * SUB
    zero = {name: 0.0 for name in names}

    def distance(x, y):
        """Signed distance into the sector (positive inside), and how far inside its outer edge"""
        wx, wy = x, y + centre
        r = math.hypot(wx, wy)
        angle = math.atan2(wx, wy)  # from straight up, clockwise
        sides = min(r * math.sin(half - angle), r * math.sin(half + angle)) - GAP
        return min(r - r1, r2 - r, sides), r2 - r, r, angle

    for py in range(px):
        row = {name: [] for name in names}
        light_row = []
        for qx in range(px):
            # Far outside the sector (and its shadow) every layer is empty
            cx = (qx + 0.5) / RES - size / 2
            cy = size / 2 - (py + 0.5) / RES
            if distance(cx, cy)[0] < -SHADOW - 1:
                for name in names:
                    row[name].append(0.0)
                light_row.append(0)
                continue
            sums = dict(zero)
            metal_light = 0.0
            for sy in range(SUB):
                for sx in range(SUB):
                    x = (qx + (sx + 0.5) / SUB) / RES - size / 2
                    y = size / 2 - (py + (sy + 0.5) / SUB) / RES
                    d, outer, r, angle = distance(x, y)
                    inside = clamp(d + 0.5)
                    sums["shadow"] += 0.85 * smooth(-SHADOW, 1.5, d)
                    if lip:
                        along = abs(r * angle)
                        sums["lip"] += clamp(min(outer - LIP_FROM, LIP_TO - outer, LIP_HALF - along) + 0.5)
                        sums["lip2"] += clamp(min(outer - LIP_FROM, LIP2_TO - outer, LIP2_HALF - along) + 0.5)
                    # The metal frame, with its caps (which may reach out of the sector)
                    alpha = inside - clamp(d - METAL + 0.5)
                    light = metal_profile(clamp(d / METAL))
                    for kx, ky in corners:
                        sa, sl = cap(x - kx, y - ky)
                        if sa > 0:
                            light = light * (1 - sa) + sl * sa
                            alpha = max(alpha, sa)
                    sums["metal"] += alpha
                    metal_light += alpha * light
                    if inside <= 0:
                        continue
                    sums["fill"] += inside
                    sums["line"] += inside - clamp(d - 1 + 0.5)
                    sums["line2"] += inside - clamp(d - 2 + 0.5)
                    sums["stripe"] += clamp(min(d, STRIPE - outer) + 0.5)
                    sums["inset"] += clamp(d - INSET + 0.5) - clamp(d - INSET - 1 + 0.5)
                    # Light towards the outer edge, none at the inner one: a soft sheen on the fill
                    sums["shade"] += inside * (1 - outer / depth) ** 2
                    # Light along the inside of the edge, fading towards the middle
                    sums["glow"] += inside * (1 - smooth(0, 11, d)) ** 1.6
                    sums["grain"] += inside * noise(x + 300, y + 300)
            for name in names:
                row[name].append(sums[name] / count)
            light_row.append(metal_light / sums["metal"] if sums["metal"] > 0 else 0)
        for name in names:
            rows[name].append(row[name])
        light_rows.append(light_row)
    for name in names:
        if name == "metal":
            write_tga(prefix + "-metal.tga", rows[name], light_rows)
        else:
            write_tga(prefix + "-" + name + ".tga", rows[name])
    return prefix


def hub_set():
    """The hub in the middle: never turned, 128 units"""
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


def jobs():
    """Every sector texture: (prefix, r1, r2, degrees, size, middle, lip), and the sizes the
    wheel needs to know: { "inner": {places: (size, middle)}, "circle": {places: (band, size, middle)} }"""
    result, sizes = [], {"inner": {}, "circle": {}}
    for places in range(MIN_PLACES, MAX_CATEGORIES + 1):
        slot = 360 / places
        size, centre = placement(INNER_R1, INNER_R2, slot)
        prefix = "ring-inner" if places == INNER_SLOTS else "ring-inner%d" % places
        result.append((prefix, INNER_R1, INNER_R2, slot, size, centre, True))
        sizes["inner"][places] = (size, centre)
    for band in range(BANDS):
        r1, r2 = band_radii(band)
        size, centre = placement(r1, r2, BAND_SLOTS[band])
        result.append(("ring-band%d" % (band + 1), r1, r2, BAND_SLOTS[band], size, centre, False))
    for places in range(MIN_PLACES, MAX_ITEMS + 1):
        band = circle_band(places)
        r1, r2 = band_radii(band)
        slot = 360 / places
        size, centre = placement(r1, r2, slot)
        result.append(("ring-circle%d" % places, r1, r2, slot, size, centre, False))
        sizes["circle"][places] = (band + 1, size, centre)
    return result, sizes


def number(value):
    return ("%.2f" % value).rstrip("0").rstrip(".")


def write_lua(sizes):
    lines = [
        "local _, ns = ...",
        "",
        "-- Generated by tools/ring_textures.py (do not edit): the ring's sector textures for each number",
        "-- of places around it. inner[places] = { size, middle }: the texture's size and how far its",
        "-- middle is from the wheel's centre, in UI units at scale 1 (Textures/ring-inner<places>-*;",
        "-- 12 places: ring-inner-*). circle[places] = { band, size, middle }: the gamepad's items around",
        "-- the whole circle, in that arc (Textures/ring-circle<places>-*).",
        "ns.RingTextures = {",
        "    inner = {",
    ]
    for places, (size, centre) in sorted(sizes["inner"].items()):
        lines.append("        [%d] = { size = %d, middle = %s }," % (places, size, number(centre)))
    lines.append("    },")
    lines.append("    circle = {")
    for places, (band, size, centre) in sorted(sizes["circle"].items()):
        lines.append("        [%d] = { band = %d, size = %d, middle = %s }," % (places, band, size, number(centre)))
    lines.append("    },")
    lines.append("}")
    with open(LUA, "w", newline="\n") as handle:
        handle.write("\n".join(lines) + "\n")


def main():
    os.makedirs(OUT, exist_ok=True)
    todo, sizes = jobs()
    write_lua(sizes)
    hub_set()
    # The largest first, so the processes finish at about the same time
    todo.sort(key=lambda job: -job[4])
    with multiprocessing.Pool() as pool:
        for prefix in pool.imap_unordered(sector_set, todo):
            print(prefix)


if __name__ == "__main__":
    main()
