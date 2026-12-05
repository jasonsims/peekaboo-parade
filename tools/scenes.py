#!/usr/bin/env python3
"""Sets up specific moments and screenshots them, for reviewing visuals.

scenes.py [out_dir]     (default shots/scenes/, plus a _sheet.png overview)
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image

from pico import Pico

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "shots", "scenes")
imgs = []


def new():
    """A fresh game, past the title."""
    p = Pico(os.path.join(ROOT, "peekaboo_parade.p8"))
    p.g.srand(3)
    p.step(25)
    p.step(1, "x")
    p.step(2)
    return p


def tp(p, ri, mx, my):
    """Teleport the player (and camera) to metatile (mx, my) of room ri."""
    x, y = ri % 3 * 128 + mx * 16 + 8, ri // 3 * 128 + my * 16 + 14
    p.lua(f"p.x={x} p.y={y} rx={ri % 3} ry={ri // 3} camx=rx*128 camy=ry*128 enter_room()")


def snap(p, name, frames=0, buttons=""):
    """Run `frames` more frames, then screenshot."""
    p.step(frames, buttons)
    im = p.screenshot(scale=3)
    im.save(os.path.join(OUT, name + ".png"))
    imgs.append(im)


def main():
    os.makedirs(OUT, exist_ok=True)

    # call in a room where a friend hides: notes, then the spot answers
    p = new()
    tp(p, 1, 3, 4)
    p.step(1, "x")
    snap(p, "call_notes", 14)
    snap(p, "call_answer", 20)
    snap(p, "call_peek", 16)

    # nobody hiding here: the arrow points to the next area
    p = new()
    p.lua("for a in all(anims) do if a.spot.ri==4 then find(a) end end")
    p.step(120)
    p.step(1, "x")
    snap(p, "hint_arrow", 40)

    # mid-scroll between rooms
    p = new()
    p.lua("p.x=192 p.y=200")
    snap(p, "scroll", 60, "d")

    # empty spots: butterflies, birds, flowers
    p = new()
    tp(p, 1, 3, 4)
    p.lua("for s in all(spots) do if s.ri==1 and not s.ani then search(s) end end")
    snap(p, "surprise", 10)

    # night woods with the parade and a peeking friend
    p = new()
    p.lua("for i=1,8 do find(anims[i]) end")
    p.step(60)
    tp(p, 8, 3, 4)
    p.lua("hist={} for i=1,140 do add(hist,{p.x-i*0.8,p.y}) end")
    p.lua("for s in all(spots) do if s.ri==8 then s.peek=30 s.wig=10 end end")
    snap(p, "woods", 40)

    # the finale
    p.lua("find(anims[9])")
    snap(p, "party", 210)
    snap(p, "card", 60)

    # every biome's ambience (standing on land in each)
    for ri, mx, my, name in (
        (2, 3, 3, "snow"),
        (6, 3, 3, "beach"),
        (3, 6, 4, "pond"),
        (0, 3, 4, "forest"),
        (5, 3, 4, "orchard"),
        (7, 3, 3, "garden"),
    ):
        p = new()
        tp(p, ri, mx, my)
        snap(p, name, 90)

    # contact sheet
    w = imgs[0].width
    cols = 3
    rows = (len(imgs) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (w + 6), rows * (w + 6)), (255, 0, 255))
    for i, im in enumerate(imgs):
        sheet.paste(im, ((i % cols) * (w + 6), (i // cols) * (w + 6)))
    sheet = sheet.resize((sheet.width // 2, sheet.height // 2), Image.NEAREST)
    sheet.save(os.path.join(OUT, "_sheet.png"))
    print(f"{len(imgs)} scenes in {OUT}")


if __name__ == "__main__":
    main()
