#!/usr/bin/env python3
"""Renders the title screen and saves it as the cart label (src/label.txt, preview in shots/label.png)."""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pico import Pico

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
p = Pico(os.path.join(ROOT, "peekaboo_parade.p8"))
p.step(int(sys.argv[1]) if len(sys.argv) > 1 else 200)
p.screenshot(scale=4).save(os.path.join(ROOT, "shots", "label.png"))
fb = p.g["__fbstr"]()
spal = p.g["__spal"]
chars = "0123456789abcdefghijklmnopqrstuv"
rows = []
for y in range(128):
    row = ""
    for x in range(128):
        c = int(spal[int(fb[y * 128 + x], 16)])
        row += chars[c - 128 + 16] if c >= 128 else chars[c]
    rows.append(row)
with open(os.path.join(ROOT, "src", "label.txt"), "w") as f:
    f.write("\n".join(rows) + "\n")
print("label saved")
