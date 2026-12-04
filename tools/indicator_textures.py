#!/usr/bin/env python3
"""Draws the gamepad direction indicator's textures (Textures/indicator-*.tga): a round dot and
the soft glow around it, white, tinted in the game by the theme. 32 x 32 pixels each.

Run from the repository: python3 tools/indicator_textures.py
"""

import math
import os
import struct

SIZE = 32
SUB = 4  # samples per pixel along each side, for smooth edges
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Textures")


def clamp(value):
    return 0.0 if value < 0 else 1.0 if value > 1 else value


def write_tga(name, fn):
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8)
    body = bytearray()
    # Rows bottom to top (the TGA default)
    for py in reversed(range(SIZE)):
        for px in range(SIZE):
            total = 0.0
            for sy in range(SUB):
                for sx in range(SUB):
                    x = px + (sx + 0.5) / SUB - SIZE / 2
                    y = SIZE / 2 - (py + (sy + 0.5) / SUB)
                    total += fn(math.hypot(x, y))
            body += bytes((255, 255, 255, int(round(clamp(total / (SUB * SUB)) * 255))))
    with open(os.path.join(OUT, name), "wb") as handle:
        handle.write(header + bytes(body))


def main():
    os.makedirs(OUT, exist_ok=True)
    # The dot fills the square but for a pixel of room, so it stays round when scaled down
    write_tga("indicator-dot.tga", lambda r: clamp(SIZE / 2 - 1 - r + 0.5))
    # The glow falls off softly to nothing at the edge
    write_tga("indicator-glow.tga", lambda r: math.exp(-(r / (SIZE / 5)) ** 2) * clamp((SIZE / 2 - r) / 3))


if __name__ == "__main__":
    main()
