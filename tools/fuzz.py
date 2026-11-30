#!/usr/bin/env python3
"""Monkey test: plays like a 5-year-old (random directions, button mashing).

Fails if the game errors, the player ends up inside a wall, the player can't
move for a long time while buttons are held (stuck), or particle/creature
lists grow past sane limits (a leak).

  fuzz.py [frames] [seed]
"""

import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pico import Pico  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIMITS = {"parts": 400, "amb": 120, "fx_star": 60}  # well above anything seen in play
STUCK_FRAMES = 900  # 15 s of held directions without moving at all


class FuzzFailure(AssertionError):
    pass


def fail(p, msg):
    p.screenshot().save(os.path.join(ROOT, "shots", "fuzz_fail.png"))
    raise FuzzFailure(f"{msg} at frame {p.frame} (screenshot: shots/fuzz_fail.png)")


def run(frames=20000, seed=1):
    """Plays `frames` random frames. Raises FuzzFailure; returns a summary."""
    rng = random.Random(seed)
    p = Pico(os.path.join(ROOT, "peekaboo_parade.p8"))
    p.g.srand(seed)
    p.step(30)
    p.step(1, "l")  # any button starts
    if p.g.mode != 1:
        fail(p, "an arrow key should start the game")

    dirs = ["", "l", "r", "u", "d", "lu", "ru", "ld", "rd", "lr", "ud"]
    cur = ""
    inside = still = 0
    last = None
    peak = dict.fromkeys(LIMITS, 0)
    rooms = set()
    for f in range(frames):
        if rng.random() < 0.03:
            cur = rng.choice(dirs)
        b = cur + ("x" if rng.random() < 0.02 else "") + ("o" if rng.random() < 0.01 else "")
        p.step(1, b, draw=(f % 7 == 0))
        g = p.g
        pos = (g.p["x"], g.p["y"])
        if g.trans is None and g.hit(*pos):
            inside += 1
            if inside > 2:
                fail(p, f"player inside a wall at {pos}")
        else:
            inside = 0
        if cur and g.trans is None and pos == last:
            still += 1
            if still > STUCK_FRAMES:
                fail(p, f"player stuck at {pos}")
        else:
            still = 0
        last = pos
        for name, limit in LIMITS.items():
            n = len(g[name])
            peak[name] = max(peak[name], n)
            if n > limit:
                fail(p, f"{name} grew to {n} (limit {limit})")
        rooms.add(int(g.ry) * 3 + int(g.rx))
        if g.party is not None and g.party > 220:
            p.step(1, "")
            p.step(1, "x")  # play again
    return f"ok: {frames} frames, found={p.g.found}, rooms visited={sorted(rooms)}, peaks={peak}"


if __name__ == "__main__":
    try:
        print(run(int(sys.argv[1]) if len(sys.argv) > 1 else 20000, int(sys.argv[2]) if len(sys.argv) > 2 else 1))
    except FuzzFailure as e:
        print("FAIL:", e)
        sys.exit(1)
