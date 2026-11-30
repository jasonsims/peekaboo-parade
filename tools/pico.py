"""Headless PICO-8 runner used for testing and screenshots.

Runs a .p8 cart's Lua in z8lua (real PICO-8 fixed-point Lua, via lupaz8) with
the drawing/input API from pico_api.lua. Not a full emulator: no audio, no
CPU limits, approximate circles. Good enough to check logic and visuals.

    from pico import Pico
    p = Pico("peekaboo_parade.p8")
    p.step(n=60, buttons="")      # run frames
    p.screenshot().save("x.png")  # render current frame
"""

import os
import sys
import warnings

warnings.filterwarnings("ignore")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".shrinko8"))

import run_pico  # noqa: E402  (shrinko8)
from pico_cart import read_cart_autodetect  # noqa: E402
from PIL import Image  # noqa: E402

PALETTE = {
    0: (0, 0, 0),
    1: (29, 43, 83),
    2: (126, 37, 83),
    3: (0, 135, 81),
    4: (171, 82, 54),
    5: (95, 87, 79),
    6: (194, 195, 199),
    7: (255, 241, 232),
    8: (255, 0, 77),
    9: (255, 163, 0),
    10: (255, 236, 39),
    11: (0, 228, 54),
    12: (41, 173, 255),
    13: (131, 118, 156),
    14: (255, 119, 168),
    15: (255, 204, 170),
    128: (41, 24, 20),
    129: (17, 29, 53),
    130: (66, 33, 54),
    131: (18, 83, 89),
    132: (116, 47, 41),
    133: (73, 51, 59),
    134: (162, 136, 121),
    135: (243, 239, 125),
    136: (190, 18, 80),
    137: (255, 108, 36),
    138: (168, 231, 46),
    139: (0, 181, 67),
    140: (6, 90, 181),
    141: (117, 70, 101),
    142: (255, 110, 89),
    143: (255, 157, 129),
}
BTN = {"l": 0, "r": 1, "u": 2, "d": 3, "o": 4, "x": 5}


def _font_lua():
    im = Image.open(os.path.join(HERE, ".shrinko8", "font.png")).convert("RGBA")
    out = []
    for ch in range(16, 256):
        gx, gy = (ch % 16) * 8, (ch // 16) * 6
        rows = []
        for y in range(6):
            bits = 0
            for x in range(8):
                p = im.getpixel((gx + x, gy + y))
                if p[3] > 0 and p[0] > 128:
                    bits |= 1 << x
            rows.append(str(bits))
        out.append(f"__font[{ch}]={{{','.join(rows)}}}")
    return "\n".join(out)


class Pico:
    def __init__(self, cart_path, init=True):
        self.rt = run_pico.create_runtime()
        g = self.rt.globals()
        g["__pyprint"] = lambda s: print("[printh]", s)
        with open(os.path.join(HERE, "pico_api.lua"), encoding="utf-8") as f:
            api = f.read()
        self.rt.execute(api)
        self.rt.execute(_font_lua())
        cart = read_cart_autodetect(cart_path)
        rom = cart.rom
        gfx = []
        for addr in range(0x2000):
            b = rom.get8(addr)
            gfx.append(f"{b & 15:x}{b >> 4:x}")
        mp = "".join(f"{rom.get8(0x2000 + i):02x}" for i in range(0x1000))
        mp += "".join(f"{rom.get8(0x1000 + i):02x}" for i in range(0x1000))
        flg = "".join(f"{rom.get8(0x3000 + i):02x}" for i in range(256))
        g["__load"]("".join(gfx), mp, flg)
        # music + sfx memory (0x3100-0x42ff), e.g. for sfx headers read with peek()
        g["__loadmem"](0x3100, "".join(f"{rom.get8(a):02x}" for a in range(0x3100, 0x4300)))
        self.rt.execute(cart.code, name=os.path.basename(cart_path))
        self.g = g
        self.frame = 0
        self.fps = 60 if g._update60 else 30
        g["__fps"] = self.fps
        if init and g._init:
            g._init()

    def set_buttons(self, buttons=""):
        mask = 0
        for ch in buttons:
            mask |= 1 << BTN[ch]
        self.g["__setbtn"](mask)

    def step(self, n=1, buttons="", draw=False):
        for _ in range(n):
            self.set_buttons(buttons)
            upd = self.g._update60 or self.g._update
            if upd:
                upd()
            self.frame += 1
            self.g["__frame"] = self.frame
            if draw and self.g._draw:
                self.g._draw()

    def draw(self):
        if self.g._draw:
            self.g._draw()

    def screenshot(self, scale=4, redraw=True):
        if redraw:
            self.draw()
        s = self.g["__fbstr"]()
        spal = self.g["__spal"]
        cols = [PALETTE[int(spal[i])] for i in range(16)]
        im = Image.new("RGB", (128, 128))
        im.putdata([cols[int(ch, 16)] for ch in s])
        if scale != 1:
            im = im.resize((128 * scale, 128 * scale), Image.NEAREST)
        return im

    def log(self, clear=True):
        lg = self.g["__log"]
        out = [lg[i + 1] for i in range(len(lg))]
        if clear:
            self.rt.execute("__log={}")
        return out

    def lua(self, code):
        return self.rt.execute(code)
