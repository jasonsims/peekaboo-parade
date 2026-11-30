"""Shared setup: build the cart once, and helpers to drive it in the harness."""

import os
import subprocess
import sys

import pytest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CART = os.path.join(ROOT, "peekaboo_parade.p8")
sys.path.insert(0, os.path.join(ROOT, "tools"))

import build  # noqa: E402
from pico import Pico  # noqa: E402

# sfx name -> id, straight from src/audio.txt
SFX = build.parse_audio(os.path.join(ROOT, "src", "audio.txt"))[1]


@pytest.fixture(scope="session", autouse=True)
def built_cart():
    """Every test runs against a fresh build of src/."""
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "build.py")], check=True, capture_output=True)
    return CART


def start_game(seed=1):
    """A harness running the cart, past the title, with the sound log cleared."""
    p = Pico(CART)
    p.g.srand(seed)
    p.step(25)
    p.step(1, "x")
    p.step(2)
    p.log()
    return p


def sfx_calls(log):
    """[(sfx id, channel or None)] from the harness sound log."""
    out = []
    for line in log:
        parts = line.split()
        if parts[0] == "sfx":
            ch = next((int(x[2:]) for x in parts[2:] if x.startswith("ch")), None)
            out.append((int(parts[1]), ch))
    return out
