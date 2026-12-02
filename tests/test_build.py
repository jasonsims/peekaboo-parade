"""The cart builder: data checks, sprite/sfx encoding, lint and size budget."""

import os
import re
import subprocess
import sys

import pytest

import build
from conftest import CART, ROOT

SHRINKO8 = os.path.join(ROOT, "tools", ".shrinko8", "shrinko8.py")


def test_sprite_swap_really_swaps(tmp_path):
    f = tmp_path / "sprites.txt"
    f.write_text(":base 8x8\n" + "ab......\n" * 8 + ":alt 8x8 from=base swap=ab,ba\n")
    sprites, _ = build.parse_sprites(str(f))
    assert sprites["alt"]["rows"][0] == "ba......"


def test_notes_must_fit_pico8_range():
    assert build.note_pitch("c0") == 0
    assert build.note_pitch("d#5") == 63
    with pytest.raises(ValueError):
        build.note_pitch("e5")


def test_short_sfx_get_a_length_so_they_free_their_channel():
    short = {"speed": 4, "loop": None, "notes": [(24, 4, 6, 0)] * 8}
    full = {"speed": 15, "loop": None, "notes": [(24, 0, 3, 0)] * 32}
    lines = build.sfx_lines({1: short, 2: full})
    assert lines[1][:8] == "00040800"  # speed 4, LEN 8
    assert lines[2][:8] == "000f0000"  # 32 notes: no LEN needed


def _room(name, rx, ry, animal):
    return {"name": name, "rx": rx, "ry": ry, "opts": {"animal": str(animal)}}


def test_world_must_have_nine_rooms_nine_animals_and_spots():
    rooms = [_room(f"r{i}", i % 3, i // 3, i + 1) for i in range(9)]
    spots = [(i, 1, 1, "bush") for i in range(9)]
    build.check_world(rooms, spots)  # fine as is

    with pytest.raises(SystemExit):
        build.check_world(rooms[:8], spots)  # a room missing
    dup = [*rooms[:8], _room("r8", 2, 2, 3)]
    with pytest.raises(SystemExit):
        build.check_world(dup, spots)  # animal 3 twice, 9 never
    with pytest.raises(SystemExit):
        build.check_world(rooms, spots[:8])  # a room with nowhere to hide


def test_every_exit_has_a_path_that_meets_the_next_room():
    rooms, legend = build.parse_rooms(os.path.join(ROOT, "src", "rooms.txt"))
    at = {(r["rx"], r["ry"]): r["rows"] for r in rooms}

    def road(rows, x, y):
        return legend.get(rows[y][x], "") in ("ground:path", "bridge")

    for (rx, ry), rows in at.items():
        for dx, dy in ((1, 0), (0, 1)):
            nxt = at.get((rx + dx, ry + dy))
            if not nxt:
                continue
            # lanes (rows/cols 3-4) of the shared edge with a path on each side
            here = {k for k in (3, 4) if road(rows, *((7, k) if dx else (k, 7)))}
            there = {k for k in (3, 4) if road(nxt, *((0, k) if dx else (k, 0)))}
            # they must meet; a narrow path may join a wide road, but not jump sideways
            assert here and there and (here <= there or there <= here), (
                f"path doesn't meet across the exit {(rx, ry)} -> {(rx + dx, ry + dy)}"
            )


def test_cart_lints_clean_and_fits_the_token_budget():
    r = subprocess.run([sys.executable, SHRINKO8, CART, "--lint", "--count"], capture_output=True, text=True)
    assert r.returncode == 0, r.stdout + r.stderr
    tokens = int(re.search(r"tokens: (\d+)", r.stdout).group(1))
    assert tokens < 8192
