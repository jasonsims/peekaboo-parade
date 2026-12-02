#!/usr/bin/env python3
"""Builds peekaboo_parade.p8 from src/.

  src/sprites.txt  pixel art (one char per pixel, hex colour, '.' = transparent)
  src/rooms.txt    3x3 world, each room 8x8 metatiles (16x16 px)
  src/audio.txt    sfx + music in a readable note format
  src/game.lua     code; `@name` is replaced with the sprite number for `name`,
                   `@@spots` / `@@rooms` etc. with generated data strings

usage: build.py [--sheet out.png] [--sprites alt_sprites.txt] [--out cart.p8]
"""

import os
import random
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
OUT = os.path.join(ROOT, "peekaboo_parade.p8")

# sprite flags
F_SOLID, F_CANOPY, F_WATER, F_PETAL, F_PRINT = 1, 2, 4, 8, 16


# ---------------------------------------------------------------- sprites
def parse_sprites(path):
    sprites = {}
    order = []
    cur = None
    with open(path, encoding="utf-8") as f:
        lines = f.readlines()
    for raw in lines:
        line = raw.rstrip("\n")
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if line.startswith(":"):
            parts = line[1:].split()
            name, size = parts[0], parts[1]
            w, h = (int(v) for v in size.split("x"))
            opts = dict(p.split("=", 1) for p in parts[2:])
            cur = {"name": name, "w": w, "h": h, "rows": [], "opts": opts}
            sprites[name] = cur
            order.append(name)
            continue
        cur["rows"].append(line.strip())
    # derived sprites: from=<name> swap=ab,cd (colour a->b)
    for name in order:
        s = sprites[name]
        src = s["opts"].get("from")
        if src:
            base = sprites[src]
            rows = list(base["rows"])
            pairs = [q for q in s["opts"].get("swap", "").split(",") if len(q) == 2]
            if pairs:
                table = str.maketrans({q[0]: q[1] for q in pairs})
                rows = [r.translate(table) for r in rows]
            if s["opts"].get("flip") == "x":
                rows = [r[::-1] for r in rows]
            s["rows"] = rows
            s["w"], s["h"] = base["w"], base["h"]
    for name in order:
        s = sprites[name]
        if len(s["rows"]) != s["h"] or any(len(r) != s["w"] for r in s["rows"]):
            bad = [(i, len(r)) for i, r in enumerate(s["rows"]) if len(r) != s["w"]]
            sys.exit(f"sprite {name}: expected {s['w']}x{s['h']}, got {len(s['rows'])} rows, bad widths {bad}")
    return sprites, order


def pack_sprites(sprites, order):
    """Places sprites on the 16x16 grid of 8x8 cells. Big sprites first."""
    used = [[False] * 16 for _ in range(16)]
    used[0][0] = True  # keep sprite 0 empty
    placed = {}
    items = sorted(order, key=lambda n: (-(sprites[n]["w"] * sprites[n]["h"]), order.index(n)))
    for name in items:
        s = sprites[name]
        cw, ch = s["w"] // 8, s["h"] // 8
        ok = False
        for cy in range(0, 16 - ch + 1):
            for cx in range(0, 16 - cw + 1):
                if cw > 1 and cx % cw and cw <= 2:
                    continue
                if all(not used[cy + j][cx + i] for j in range(ch) for i in range(cw)):
                    for j in range(ch):
                        for i in range(cw):
                            used[cy + j][cx + i] = True
                    placed[name] = cy * 16 + cx
                    ok = True
                    break
            if ok:
                break
        if not ok:
            sys.exit(f"sprite sheet full when placing {name}")
    free = sum(1 for r in used for c in r if not c)
    return placed, free


def sheet_pixels(sprites, placed):
    px = [[0] * 128 for _ in range(128)]
    for name, n in placed.items():
        s = sprites[name]
        ox, oy = (n % 16) * 8, (n // 16) * 8
        for y, row in enumerate(s["rows"]):
            for x, ch in enumerate(row):
                px[oy + y][ox + x] = 0 if ch == "." else int(ch, 16)
    return px


def sprite_flags(sprites, placed):
    flags = [0] * 256
    for name, n in placed.items():
        s = sprites[name]
        f = s["opts"].get("flags")
        if not f:
            continue
        vals = [int(v) for v in f.split(",")]
        cw, ch = s["w"] // 8, s["h"] // 8
        if len(vals) == 1:
            vals = vals * (cw * ch)
        k = 0
        for j in range(ch):
            for i in range(cw):
                flags[n + j * 16 + i] = vals[k]
                k += 1
    return flags


def tiles_of(sprites, placed, name):
    """List of 8x8 tile ids of a sprite in row-major order."""
    s = sprites[name]
    n = placed[name]
    return [[n + j * 16 + i for i in range(s["w"] // 8)] for j in range(s["h"] // 8)]


def top_row(sprite):
    for y, r in enumerate(sprite["rows"]):
        if r.strip("."):
            return y
    return 0


# ---------------------------------------------------------------- rooms
def parse_rooms(path):
    rooms = []
    legend = {}
    cur = None
    with open(path, encoding="utf-8") as f:
        lines = f.readlines()
    for raw in lines:
        line = raw.rstrip("\n")
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if line.startswith("legend "):
            _, ch, val = line.split(None, 2)
            legend[ch] = val
            continue
        if line.startswith("room "):
            parts = line[5:].split()
            cur = {
                "name": parts[0],
                "rx": int(parts[1]),
                "ry": int(parts[2]),
                "opts": dict(p.split("=", 1) for p in parts[3:]),
                "rows": [],
            }
            rooms.append(cur)
            continue
        cur["rows"].append(line.strip())
    for r in rooms:
        if len(r["rows"]) != 8 or any(len(x) != 8 for x in r["rows"]):
            sys.exit(f"room {r['name']} must be 8x8 metatiles")
    return rooms, legend


GROUNDS = {
    # name: (fill colour, [(tile, weight), ...])
    "grass": (11, [("grass", 70), ("grass_t", 14), ("grass_f1", 5), ("grass_f2", 4)]),
    "meadow": (11, [("grass", 40), ("grass_t", 14), ("grass_f1", 18), ("grass_f2", 16)]),
    "forest": (3, [("floor", 66), ("floor_l", 12), ("floor_t", 22)]),
    "snow": (7, [("snow", 80), ("snow_s", 20)]),
    "sand": (15, [("sand", 80), ("sand_s", 10), ("sand_t", 6)]),
    "woods": (3, [("floor", 60), ("floor_t", 20), ("floor_m", 12)]),
    "path": (15, [("path", 85), ("path_p", 15)]),
}


def build_map(rooms, legend, sprites, placed):
    """Returns 128x32 map (list of rows of tile ids) and room metadata."""
    rng = random.Random(7)
    grid = [[0] * 128 for _ in range(32)]
    spots = []
    meta = []

    def pick(ground):
        _, opts = GROUNDS[ground]
        tot = sum(w for _, w in opts)
        r = rng.uniform(0, tot)
        for name, w in opts:
            r -= w
            if r <= 0:
                return placed[name]
        return placed[opts[0][0]]

    for room in rooms:
        i = room["ry"] * 3 + room["rx"]
        mx, my = (i % 8) * 16, (i // 8) * 16
        ground = room["opts"].get("ground", "grass")
        rows = room["rows"]

        def at(x, y, rows=rows):
            if 0 <= x < 8 and 0 <= y < 8:
                return rows[y][x]
            return None

        def put(tx, ty, t, mx=mx, my=my):
            grid[my + ty][mx + tx] = t

        done = set()
        for y in range(8):
            for x in range(8):
                ch = rows[y][x]
                tx, ty = x * 2, y * 2
                if (x, y) in done:
                    continue
                spec = legend.get(ch, "ground")
                kind, _, arg = spec.partition(":")
                if ch.isdigit():
                    # hiding spot: ground underneath, object added in code
                    kind = "ground"
                    spots.append((i, x, y, room["opts"]["spot" + ch]))
                if kind == "ground":
                    g = arg or ground
                    for j in range(2):
                        for k in range(2):
                            put(tx + k, ty + j, pick(g))
                elif kind == "meta":
                    t = tiles_of(sprites, placed, arg)
                    for j in range(2):
                        for k in range(2):
                            put(tx + k, ty + j, t[j][k])
                elif kind == "big":
                    # multi-metatile sprite anchored at its top-left char
                    t = tiles_of(sprites, placed, arg)
                    th, tw = len(t), len(t[0])
                    for j in range(th):
                        for k in range(tw):
                            put(tx + k, ty + j, t[j][k])
                    for j in range(th // 2):
                        for k in range(tw // 2):
                            done.add((x + k, y + j))
                elif kind == "water":
                    up = at(x, y - 1)
                    upw = up is None or legend.get(up, "").startswith(("water", "lily", "bridge"))
                    top = placed["water_top"] if not upw else placed["water"]
                    for j in range(2):
                        for k in range(2):
                            if j == 0:
                                put(tx + k, ty + j, top)
                            else:
                                put(tx + k, ty + j, placed["water2"] if (x + k) % 2 else placed["water"])
                elif kind == "lily":
                    for j in range(2):
                        for k in range(2):
                            put(tx + k, ty + j, placed["water"])
                    put(tx + (x + y) % 2, ty + 1, placed["lily"])
                    put(tx + 1 - (x + y) % 2, ty, placed["water2"])
                elif kind == "bridge":
                    for j in range(2):
                        for k in range(2):
                            put(tx + k, ty + j, placed["bridge"])
                elif kind == "tiles":
                    names = arg.split(",")
                    for j in range(2):
                        for k in range(2):
                            nm = names[j * 2 + k]
                            if nm in GROUNDS:
                                put(tx + k, ty + j, pick(nm))
                            else:
                                put(tx + k, ty + j, placed[nm])
                else:
                    sys.exit(f"unknown legend kind {kind} for {ch!r}")
        autotile(grid, mx, my, placed, EDGE.get(ground, ""))
        meta.append((i, room))
    return grid, spots, meta


# path edge fringe colour per ground (sprites path_t3, path_t7...)
EDGE = {"forest": "3", "woods": "3", "snow": "7"}


def autotile(grid, mx, my, placed, edge_suffix=""):
    """Edges for water and paths, at 8x8 resolution inside one room."""
    water = {placed[n] for n in ("water", "water2", "water_top", "lily")}
    path = {placed[n] for n in ("path", "path_p")}
    src = [row[mx : mx + 16] for row in grid[my : my + 16]]

    def get(x, y, default):
        if 0 <= x < 16 and 0 <= y < 16:
            return src[y][x]
        return default

    for y in range(16):
        for x in range(16):
            t = src[y][x]
            if t in water and t != placed["lily"]:
                up = get(x, y - 1, t)
                lt = get(x - 1, y, t)
                rt = get(x + 1, y, t)
                land_u = up not in water
                land_l, land_r = lt not in water, rt not in water
                if land_u and land_l:
                    n = "water_tl"
                elif land_u and land_r:
                    n = "water_tr"
                elif land_u:
                    n = "water_top"
                elif land_l:
                    n = "water_l"
                elif land_r:
                    n = "water_r"
                else:
                    continue
                grid[my + y][mx + x] = placed[n]
            elif t in path:
                edge = [(0, -1, "path_t"), (0, 1, "path_b"), (-1, 0, "path_l"), (1, 0, "path_r")]
                for dx, dy, n in edge:
                    if get(x + dx, y + dy, t) not in path:
                        grid[my + y][mx + x] = placed[n + edge_suffix]
                        break


# ---------------------------------------------------------------- audio
NOTE_NAMES = {"c": 0, "c#": 1, "d": 2, "d#": 3, "e": 4, "f": 5, "f#": 6, "g": 7, "g#": 8, "a": 9, "a#": 10, "b": 11}
FX = {"": 0, "s": 1, "v": 2, "d": 3, "<": 4, ">": 5, "a": 6, "A": 7}


def note_pitch(tok):
    m = re.match(r"([a-g]#?)(\d)", tok)
    if not m:
        raise ValueError(tok)
    pitch = NOTE_NAMES[m.group(1)] + 12 * int(m.group(2))  # pico-8 octaves: a2 = 440hz
    if not 0 <= pitch <= 63:
        raise ValueError(f"note {tok} is out of range (c0..d#5)")
    return pitch


def parse_audio(path):
    """sfx <id> <name> speed=<n> [loop=a-b]
      notes: <note><oct>[.wave][.vol][.fx] ... ; '-' = silence; '=' repeat previous
    music <id> [flags] <s0> <s1> <s2> <s3>   (use -- for empty channel)
    """
    sfx = {}
    names = {}
    music = []
    cur = None
    with open(path, encoding="utf-8") as f:
        lines = f.readlines()
    for raw in lines:
        line = re.split(r"(?:^|\s)#", raw, maxsplit=1)[0].strip()  # '#' in d#5 is a sharp
        if not line:
            continue
        if line.startswith("sfx "):
            parts = line.split()
            sid, name = int(parts[1]), parts[2]
            opts = dict(p.split("=", 1) for p in parts[3:])
            cur = {
                "speed": int(opts.get("speed", 16)),
                "loop": opts.get("loop"),
                "notes": [],
                "wave": int(opts.get("wave", 0)),
                "vol": int(opts.get("vol", 5)),
                "fx": opts.get("fx", ""),
            }
            sfx[sid] = cur
            names[name] = sid
            continue
        if line.startswith("music "):
            parts = line.split()
            mid = int(parts[1])
            rest = parts[2:]
            flags = 0
            if rest and rest[0].startswith("["):
                fl = rest.pop(0).strip("[]")
                flags = (1 if "begin" in fl else 0) | (2 if "loop" in fl else 0) | (4 if "stop" in fl else 0)
            chans = [64 if c == "--" else names.get(c, int(c) if c.isdigit() else None) for c in rest]
            if None in chans:
                sys.exit(f"music {mid}: unknown sfx in {rest}")
            music.append((mid, flags, chans))
            continue
        for tok in line.split():
            if tok == "-":
                cur["notes"].append((0, 0, 0, 0))
                continue
            if tok == "=" and cur["notes"]:
                cur["notes"].append(cur["notes"][-1])
                continue
            parts = tok.split(".")
            p = note_pitch(parts[0])
            w = int(parts[1]) if len(parts) > 1 and parts[1] != "" else cur["wave"]
            v = int(parts[2]) if len(parts) > 2 and parts[2] != "" else cur["vol"]
            f = FX[parts[3]] if len(parts) > 3 else FX[cur["fx"]]
            cur["notes"].append((p, w, v, f))
    return sfx, names, music


def sfx_lines(sfx):
    lines = []
    for sid in range(64):
        s = sfx.get(sid)
        if not s:
            lines.append("00" + "10" + "0000" + "0" * 160)
            continue
        notes = (s["notes"] + [(0, 0, 0, 0)] * 32)[:32]
        if len(s["notes"]) > 32:
            sys.exit(f"sfx {sid} has more than 32 notes")
        la, lb = 0, 0
        if s["loop"]:
            la, lb = (int(v) for v in s["loop"].split("-"))
        elif len(s["notes"]) < 32:
            # LEN: first loop value set, second 0. the sfx stops after its
            # last note instead of holding the channel for 32 silent notes
            la = len(s["notes"])
        head = "{:02x}{:02x}{:02x}{:02x}".format(0, s["speed"], la, lb)
        body = "".join(f"{p:02x}{w:x}{v:x}{f:x}" for p, w, v, f in notes)
        lines.append(head + body)
    # trim trailing empty sfx
    while lines and lines[-1] == "00" + "10" + "0000" + "0" * 160:
        lines.pop()
    return lines


def music_lines(music):
    out = ["00 40404040"] * 64
    for mid, flags, chans in music:
        out[mid] = "{:02x} {}".format(flags, "".join(f"{c:02x}" for c in chans))
    while out and out[-1] == "00 40404040":
        out.pop()
    return out


# ---------------------------------------------------------------- main
def check_world(rooms, spots):
    """The game assumes exactly 9 rooms, animals 1-9 once each, and at least
    one hiding spot per room. Catch mistakes here instead of as a runtime crash."""
    cells = sorted(r["ry"] * 3 + r["rx"] for r in rooms)
    if cells != list(range(9)):
        sys.exit(f"rooms.txt: need each room 0-8 exactly once, got {cells}")
    animals = sorted(int(r["opts"].get("animal", 0)) for r in rooms)
    if animals != list(range(1, 10)):
        sys.exit(f"rooms.txt: need animals 1-9 exactly once, got {animals}")
    for r in rooms:
        ri = r["ry"] * 3 + r["rx"]
        if not any(sp[0] == ri for sp in spots):
            sys.exit(f"rooms.txt: room {r['name']} has no hiding spots (digits 1-3)")


def main():
    global OUT
    if "--out" in sys.argv:
        OUT = os.path.abspath(sys.argv[sys.argv.index("--out") + 1])
    sprite_src = os.path.join(SRC, "sprites.txt")
    if "--sprites" in sys.argv:
        sprite_src = os.path.abspath(sys.argv[sys.argv.index("--sprites") + 1])
    sprites, order = parse_sprites(sprite_src)
    placed, free = pack_sprites(sprites, order)
    px = sheet_pixels(sprites, placed)
    flags = sprite_flags(sprites, placed)
    rooms, legend = parse_rooms(os.path.join(SRC, "rooms.txt"))
    grid, spots, meta = build_map(rooms, legend, sprites, placed)
    check_world(rooms, spots)

    # generated data for the code
    gen = {}
    # spots: room index, metatile x, y, sprite, peek-top (px from top of sprite)
    sp = []
    for ri, x, y, kind in spots:
        sp.append(f"{ri},{x},{y},{placed[kind]},{top_row(sprites[kind])}")
    gen["spots"] = ";".join(sp)
    rm = []
    for _ri, room in sorted(meta, key=lambda m: m[0]):
        o = room["opts"]
        rm.append(f"{GROUNDS[o.get('ground', 'grass')][0]},{o.get('fx', 0)},{o.get('animal', '0')}")
    gen["rooms"] = ";".join(rm)

    with open(os.path.join(SRC, "game.lua"), encoding="utf-8") as f:
        code = f.read()

    def sub_gen(m):
        return gen[m.group(1)]

    code = re.sub(r"@@(\w+)", sub_gen, code)

    def sub_spr(m):
        nm = m.group(1)
        if nm not in placed:
            sys.exit(f"game.lua references unknown sprite @{nm}")
        return str(placed[nm])

    code = re.sub(r"@([a-z_][a-z0-9_]*)", sub_spr, code)

    sfx, sfx_names, music = parse_audio(os.path.join(SRC, "audio.txt"))

    def sub_sfx(m):
        nm = m.group(1)
        if nm not in sfx_names:
            sys.exit(f"game.lua references unknown sfx ${nm}")
        return str(sfx_names[nm])

    code = re.sub(r"(?<!--)\$([a-z_][a-z0-9_]*)", sub_sfx, code)  # skip --$lint hints

    out = ["pico-8 cartridge // http://www.pico-8.com", "version 41", "__lua__"]
    out += code.rstrip("\n").split("\n")
    out.append("__gfx__")
    for y in range(128):
        out.append("".join(f"{c:x}" for c in px[y]))
    out.append("__label__")
    label_path = os.path.join(SRC, "label.txt")
    if os.path.exists(label_path):
        with open(label_path) as f:
            out += f.read().split()
    else:
        out += ["0" * 128] * 128
    out.append("__gff__")
    for y in range(2):
        out.append("".join(f"{f:02x}" for f in flags[y * 128 : (y + 1) * 128]))
    out.append("__map__")
    for y in range(32):
        out.append("".join(f"{t:02x}" for t in grid[y]))
    out.append("__sfx__")
    out += sfx_lines(sfx)
    out.append("__music__")
    out += music_lines(music)
    out.append("")
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(out))
    import json

    man = {n: {"n": placed[n], "w": sprites[n]["w"], "h": sprites[n]["h"]} for n in placed}
    man["__spots"] = [list(x) for x in spots]
    man["__fill"] = {ri: GROUNDS[room["opts"].get("ground", "grass")][0] for ri, room in meta}
    with open(os.path.join(ROOT, "tools", ".manifest.json"), "w") as f:
        json.dump(man, f)
    print(f"wrote {OUT}: {len(placed)} sprites, {free} free 8x8 cells, {len(spots)} spots")

    if "--sheet" in sys.argv:
        from PIL import Image, ImageDraw

        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        from pico import PALETTE

        z = 6
        im = Image.new("RGB", (128 * z, 128 * z), (40, 40, 40))
        d = ImageDraw.Draw(im)
        for y in range(128):
            for x in range(128):
                c = px[y][x]
                if c:
                    d.rectangle([x * z, y * z, x * z + z - 1, y * z + z - 1], fill=PALETTE[c])
        for name, n in placed.items():
            s = sprites[name]
            x0, y0 = (n % 16) * 8 * z, (n // 16) * 8 * z
            d.rectangle([x0, y0, x0 + s["w"] * z - 1, y0 + s["h"] * z - 1], outline=(90, 90, 90))
            d.text((x0 + 2, y0 + 1), name[:10], fill=(255, 255, 255))
        im.save(sys.argv[sys.argv.index("--sheet") + 1])


if __name__ == "__main__":
    main()
