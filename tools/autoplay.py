#!/usr/bin/env python3
"""Plays a whole game headlessly to check the level can be finished.

Walks (BFS on a 2px grid using the game's own collision) to every hiding spot
that holds an animal, bumps into it, and waits for the finale. Saves
screenshots and an optional GIF.

  autoplay.py [--seed N] [--gif out.gif] [--shots dir] [--empty]
     --empty   also search empty spots on the way (checks surprises)
"""

import argparse
import os
import sys
from collections import deque

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pico import Pico

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = 2  # grid step in px


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--gif")
    ap.add_argument("--video", help="mp4 of the run (needs ffmpeg)")
    ap.add_argument("--call", action="store_true", help="call out on entering each room")
    ap.add_argument("--gif-every", type=int, default=3)
    ap.add_argument("--shots")
    ap.add_argument("--empty", action="store_true")
    ap.add_argument("--max-frames", type=int, default=20000)
    ap.add_argument("--check", action="store_true", help="only check every open tile and spot is reachable")
    a = ap.parse_args(argv)

    p = Pico(os.path.join(ROOT, "peekaboo_parade.p8"))
    g = p.g
    g.srand(a.seed)
    frames = []
    shots = []
    vid = None
    if a.video:
        import subprocess

        vid = subprocess.Popen(
            [
                "ffmpeg",
                "-y",
                "-loglevel",
                "error",
                "-f",
                "rawvideo",
                "-pix_fmt",
                "rgb24",
                "-s",
                "512x512",
                "-r",
                "30",
                "-i",
                "-",
                "-c:v",
                "libx264",
                "-pix_fmt",
                "yuv420p",
                "-crf",
                "20",
                "-preset",
                "slow",
                a.video,
            ],
            stdin=subprocess.PIPE,
        )
    if a.shots:
        os.makedirs(a.shots, exist_ok=True)

    def tick(buttons="", n=1):
        for _ in range(n):
            p.step(1, buttons)
            if a.gif and p.frame % a.gif_every == 0:
                frames.append(p.screenshot(scale=2))
            if vid and p.frame % 2 == 0:
                vid.stdin.write(p.screenshot(scale=4).tobytes())

    def shot(name):
        if a.shots:
            path = os.path.join(a.shots, f"{len(shots):02d}_{name}.png")
            p.screenshot().save(path)
            shots.append(path)

    tick("", 30)
    shot("title")
    tick("x", 1)
    tick("", 20)
    shot("start")

    hit = g.hit

    def free(x, y):
        return not hit(x, y)

    def bfs(sx, sy, goals):
        start = (int(sx) // G * G, int(sy) // G * G)
        goals = {(gx // G * G, gy // G * G) for gx, gy in goals}
        prev = {start: None}
        q = deque([start])
        while q:
            cur = q.popleft()
            if cur in goals:
                path = []
                while cur:
                    path.append(cur)
                    cur = prev[cur]
                return path[::-1]
            x, y = cur
            for dx, dy in ((G, 0), (-G, 0), (0, G), (0, -G)):
                n = (x + dx, y + dy)
                if n in prev or not (0 <= n[0] < 384 and 0 <= n[1] < 384):
                    continue
                if free(*n):
                    prev[n] = cur
                    q.append(n)
        return None

    def approaches(s):
        sx, sy = int(s["x"]), int(s["y"])
        # (stand x, stand y, push buttons)
        return [(sx + 8, sy + 22, "u"), (sx + 8, sy + 4, "d"), (sx - 6, sy + 12, "r"), (sx + 22, sy + 12, "l")]

    def targets():
        out = []
        spots = g.spots
        for i in range(1, len(spots) + 1):
            s = spots[i]
            if s["done"]:
                continue
            ani = s["ani"]
            if (ani and ani["st"] == 0) or a.empty:
                out.append(s)
        return out

    if a.check:
        return check(g, free)

    stuck = 0
    seen_rooms = set()
    called = set()
    while p.frame < a.max_frames:
        if g.party is not None:
            break
        if g.trans is not None:
            tick("", 1)
            continue
        here = int(g.ry) * 3 + int(g.rx)
        if a.call and here not in called:
            called.add(here)
            tick("", 10)
            tick("x", 1)
            tick("", 70)
        ts = targets()
        if not ts:
            tick("", 1)
            if not any(g.anims[i]["st"] < 3 for i in range(1, 10)):
                tick("", 5)
            continue
        px, py = g.p["x"], g.p["y"]
        goals = {}
        for s in ts:
            for gx, gy, push in approaches(s):
                if free(gx, gy):
                    goals[(gx // G * G, gy // G * G)] = (s, push)
        path = bfs(px, py, list(goals))
        if not path:
            print("no path from", px, py, "to", [(s["x"], s["y"]) for s in ts])
            shot("stuck")
            return 1
        end = path[-1]
        s, push = goals[end]
        # follow up to 40 steps of the path
        for wx, wy in path[1:41]:
            for _ in range(30):
                px, py = g.p["x"], g.p["y"]
                if g.trans is not None:
                    tick("", 1)
                    break
                dx, dy = wx - px, wy - py
                if abs(dx) < 1 and abs(dy) < 1:
                    break
                b = ""
                if abs(dx) >= 1:
                    b += "r" if dx > 0 else "l"
                elif abs(dy) >= 1:
                    b += "d" if dy > 0 else "u"
                tick(b, 1)
            if g.trans is not None:
                break
        if g.trans is None and abs(g.p["x"] - end[0]) < 2 and abs(g.p["y"] - end[1]) < 2:
            for _ in range(12):
                tick(push, 1)
                if s["done"]:
                    break
            if s["done"]:
                ri = int(s["ri"])
                if ri not in seen_rooms:
                    seen_rooms.add(ri)
                tick("", 40)
                shot(f"found_r{int(s['ri'])}")
                stuck = 0
            else:
                stuck += 1
        if stuck > 20:
            print("stuck pushing", s["x"], s["y"], push)
            shot("stuck")
            return 1

    if g.party is None:
        print("no party after", p.frame, "frames")
        shot("timeout")
        return 1
    tick("", 100)
    shot("party")
    tick("", 120)
    shot("card")
    # wander a bit during the party
    tick("l", 40)
    shot("card2")
    print(f"finished: found={g.found} score={g.score} frames={p.frame} ({p.frame / 60:.0f}s)")
    tick("x", 1)
    tick("", 30)
    shot("restart")
    if g.found != 0 or g.party is not None:
        print("play again did not start a new game")
        return 1
    if vid:
        vid.stdin.close()
        vid.wait()
        print("video", a.video)
    if a.gif and frames:
        frames[0].save(a.gif, save_all=True, append_images=frames[1:], duration=int(1000 / 60 * a.gif_every), loop=0)
        print("gif", a.gif, len(frames), "frames")
    return 0


def check(g, free):
    """Flood fill from the start; every open metatile and every spot must be reachable."""
    start = (int(g.p["x"]) // G * G, int(g.p["y"]) // G * G)
    seen = {start}
    q = deque([start])
    while q:
        x, y = q.popleft()
        for dx, dy in ((G, 0), (-G, 0), (0, G), (0, -G)):
            n = (x + dx, y + dy)
            if n not in seen and 0 <= n[0] < 384 and 0 <= n[1] < 384 and free(*n):
                seen.add(n)
                q.append(n)
    bad = 0
    spots = g.spots
    spot_cells = set()
    for i in range(1, len(spots) + 1):
        s = spots[i]
        spot_cells.add((int(s["x"]) // 16, int(s["y"]) // 16))
        ok = False
        sx, sy = int(s["x"]), int(s["y"])
        for gx, gy in ((sx + 8, sy + 22), (sx + 8, sy + 4), (sx - 6, sy + 12), (sx + 22, sy + 12)):
            if (gx // G * G, gy // G * G) in seen:
                ok = True
        if not ok:
            print(f"spot unreachable: room {int(s['ri'])} at metatile {(sx % 128) // 16},{(sy % 128) // 16}")
            bad += 1
    for my in range(24):
        for mx in range(24):
            if (mx, my) in spot_cells:
                continue
            pts = [(mx * 16 + dx, my * 16 + dy) for dx in range(0, 16, G) for dy in range(0, 16, G)]
            opn = [pt for pt in pts if free(*pt) and not g.fget(g.tile(pt[0], pt[1] - 3), 1)]
            if opn and not any(pt in seen for pt in opn):
                ri = (my // 8) * 3 + mx // 8
                print(f"open but unreachable: room {ri} metatile {mx % 8},{my % 8}")
                bad += 1
    # each room must also be connected on its own (no pockets you can only
    # reach by going round through other rooms)
    for ri in range(9):
        ox, oy = ri % 3 * 128, ri // 3 * 128
        pts = [
            (x, y)
            for x in range(ox, ox + 128, G)
            for y in range(oy, oy + 128, G)
            if free(x, y) and not g.fget(g.tile(x, y - 3), 1)
        ]
        if not pts:
            continue
        ptset = set(pts)
        comp = {pts[len(pts) // 2]}
        q = deque(comp)
        while q:
            x, y = q.popleft()
            for dx, dy in ((G, 0), (-G, 0), (0, G), (0, -G)):
                n = (x + dx, y + dy)
                if n in ptset and n not in comp:
                    comp.add(n)
                    q.append(n)
        cells = {((x % 128) // 16, (y % 128) // 16) for (x, y) in ptset - comp}
        if len(comp) < len(ptset) // 2:
            cells = {((x % 128) // 16, (y % 128) // 16) for (x, y) in comp}
        if cells:
            print(f"room {ri} split: pocket metatiles {sorted(cells)}")
            bad += 1
    print("check:", "OK" if not bad else f"{bad} problems")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
