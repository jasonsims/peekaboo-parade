#!/usr/bin/env python3
"""Art previews straight from the built cart (no game code needed).

preview.py zoo   out.png   actors with outline on grass/sand/snow/night
preview.py world out.png   the whole 3x3 world map with hiding spots
"""

import json
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from pico import PALETTE as _P

# mirror the game's display palette swaps (pal({[11]=139,[3]=131},1))
PALETTE = dict(_P)
PALETTE[11], PALETTE[3] = _P[139], _P[131]
SCENERY = ("tree", "apple", "pine", "snowpine", "palm", "rock")


def load():
    """Sprite manifest (from build.py) and the cart's gfx/map sections."""
    with open(os.path.join(HERE, ".manifest.json")) as f:
        man = json.load(f)
    sec, cur = {}, None
    with open(os.path.join(ROOT, "peekaboo_parade.p8"), encoding="utf-8") as f:
        for raw in f:
            line = raw.rstrip("\n")
            if line.startswith("__") and line.endswith("__"):
                cur = line[2:-2]
                sec[cur] = []
            elif cur:
                sec[cur].append(line)
    gfx = [[int(c, 16) for c in row] for row in sec["gfx"]]
    mp = [[int(row[i : i + 2], 16) for i in range(0, 256, 2)] for row in sec["map"]]
    return man, gfx, mp


def blit(img, gfx, n, x, y, w=8, h=8, outline=False):
    sx, sy = (n % 16) * 8, (n // 16) * 8
    px = img.load()

    def put(X, Y, c):
        if 0 <= X < img.width and 0 <= Y < img.height:
            px[X, Y] = PALETTE[c]

    pts = [(x + i, y + j, gfx[sy + j][sx + i]) for j in range(h) for i in range(w) if gfx[sy + j][sx + i]]
    if outline:
        for X, Y, _ in pts:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                put(X + dx, Y + dy, 0)
    for X, Y, c in pts:
        put(X, Y, c)


def zoo(out):
    man, gfx, _ = load()
    big = [n for n, v in man.items() if not n.startswith("__") and v["w"] == 16 and v["h"] == 16]
    actors = [n for n in big if not n.startswith(SCENERY)]
    bgs = [11, 15]
    cols, cell = 8, 22
    rows = (len(actors) + cols - 1) // cols
    img = Image.new("RGB", (cols * cell, rows * cell), PALETTE[11])
    for k, n in enumerate(actors):
        cx, cy = (k % cols) * cell, (k // cols) * cell
        img.paste(PALETTE[bgs[(k // cols) % 2]], (cx, cy, cx + cell, cy + cell))
        blit(img, gfx, man[n]["n"], cx + 3, cy + 3, 16, 16, outline=True)
    small = [n for n in man if n.startswith("f_")]
    small += ["star", "heart", "bang", "arrow", "glint", "fly", "fly2", "bird", "bird2"]
    strip = Image.new("RGB", (cols * cell, 14), PALETTE[1])
    for k, n in enumerate(small):
        blit(strip, gfx, man[n]["n"], 2 + k * 10, 3, outline=n != "glint")
    full = Image.new("RGB", (img.width, img.height + strip.height))
    full.paste(img, (0, 0))
    full.paste(strip, (0, img.height))
    full.resize((full.width * 5, full.height * 5), Image.NEAREST).save(out)


def world(out, scale=2):
    man, gfx, mp = load()
    img = Image.new("RGB", (384, 384))
    for ri in range(9):
        rx, ry = ri % 3, ri // 3
        mx, my = (ri % 8) * 16, (ri // 8) * 16
        img.paste(PALETTE[man["__fill"][str(ri)]], (rx * 128, ry * 128, rx * 128 + 128, ry * 128 + 128))
        for ty in range(16):
            for tx in range(16):
                t = mp[my + ty][mx + tx]
                if t:
                    blit(img, gfx, t, rx * 128 + tx * 8, ry * 128 + ty * 8)
    for ri, x, y, kind in man["__spots"]:
        rx, ry = ri % 3, ri // 3
        blit(img, gfx, man[kind]["n"], rx * 128 + x * 16, ry * 128 + y * 16, 16, 16, outline=True)
    for k in (128, 256):  # room borders
        img.paste((255, 0, 255), (k, 0, k + 1, 384))
        img.paste((255, 0, 255), (0, k, 384, k + 1))
    img.resize((384 * scale, 384 * scale), Image.NEAREST).save(out)


if __name__ == "__main__":
    {"zoo": zoo, "world": world}[sys.argv[1]](sys.argv[2])
