#!/usr/bin/env python3
"""Tests the cart in the REAL PICO-8 (headless, `pico8 -x`).

Appends a small driver to a copy of the cart that overrides btn()/btnp() with
scripted input, steps _update60/_draw itself, dumps real screen memory for
screenshots, and tracks the CPU meter (stat(1)) every frame. Then a random
"button masher" runs for a while to catch runtime errors the headless Lua
harness can't (differences in the real API).

  realpico.py [--out shots/real] [--mash 3000]

CPU: stat(1) is reported against a 30fps frame here, so the 60fps budget is 0.5.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from PIL import Image  # noqa: E402

from pico import PALETTE  # noqa: E402

PICO8 = shutil.which("pico8") or os.path.expanduser("~/.local/opt/pico-8/pico8")

DRIVER = r"""
-- ===== realpico test driver (appended) =====
__inp,__prv,__maxc,__maxw,__n=0,0,0,"",0
__tags,__tagl={},{}
btn=function(i,p)
 if (p and p>0) return false
 if (i==nil) return __inp
 return ((__inp>>i)&1)==1
end
btnp=function(i,p)
 if (p and p>0) return false
 local n=__inp&~__prv
 if (i==nil) return n
 return ((n>>i)&1)==1
end
function __run(n,inp,tag)
 for i=1,n do
  __prv,__inp=__inp,inp
  local c0=stat(1)
  _update60() _draw()
  local c=stat(1)-c0
  __n+=1
  if (c>__maxc) __maxc,__maxw=c,tag
  if (not __tags[tag]) __tags[tag]=0 add(__tagl,tag)
  if (c>__tags[tag]) __tags[tag]=c
  flip()
 end
end
function __shot(name)
 _draw()
 printh("@shot "..name)
 for y=0,127 do
  local s=""
  for x=0,63 do s..=sub(tostr(peek(0x6000+y*64+x),1),5,6) end
  printh(s)
 end
 local s=""
 for i=0,15 do s..=peek(0x5f10+i).."," end
 printh("@pal "..s)
end
function __cpu(tag)
 printh("@cpu "..tag.." "..__maxc.." "..__maxw)
end
_init()
-- start every run with the tutorial
-- puppy: .pico8home keeps cart data
dset(1,0)
__SCRIPT__
for t in all(__tagl) do printh("@cpu_tag "..t.." "..__tags[t]) end
printh("@cpu total "..__maxc.." "..__maxw)
printh("@done "..__n)
_init,_update60,_update,_draw=nil,nil,nil,nil
"""

SCRIPT = r"""
__run(170,0,"title")
__shot("title")
__run(1,32,"start") __run(30,0,"start")
__shot("start")
__run(60,2,"walk") __run(30,0,"find")
__shot("found_puppy")
__run(1,32,"call") __run(12,0,"call")
__shot("call")
__run(40,0,"walk")
-- the meadow: call, and the bunny answers
p.x,p.y,rx,ry,camx,camy=1*128+56,60,1,0,128,0
enter_room()
__run(1,32,"call2") __run(40,0,"answer")
__shot("answer")
-- scroll from home down to the garden
new_game()
p.x,p.y=192,200
__run(70,8,"scroll")
__shot("scroll")
__run(20,0,"scroll")
-- into the house: kick the ball, the mirror, back out
new_game()
p.x,p.y=160,196
__run(40,4,"house")
p.x,p.y=70,85
__run(14,2,"house")
p.x,p.y=96,70
__run(20,4,"house")
__shot("house")
p.x=64
__run(90,8,"house")
__shot("house_out")
-- night woods with a full parade, then the finale
for i=1,8 do find(anims[i]) end
__run(70,0,"parade")
-- the whole parade swimming in the sea
p.x,p.y,rx,ry,camx,camy=24,2*128+120,0,2,0,256
enter_room()
hist={} for i=1,140 do add(hist,{p.x+i*0.7,p.y}) end
for a in all(parade) do a.st,a.x,a.y=3,p.x+a.slot*10,p.y end
__run(20,1,"swim")
__shot("swim")
p.x,p.y,rx,ry,camx,camy=2*128+56,2*128+60,2,2,256,256
enter_room()
hist={} for i=1,140 do add(hist,{p.x-i*0.8,p.y}) end
__run(30,2,"woods")
__shot("woods")
find(anims[9])
__run(100,0,"party_start")
__run(110,0,"party")
__shot("party")
__run(90,0,"party_card")
__shot("card")
__cpu("scripted")
-- random button masher, like a 5-year-old
new_game()
local cur=0
for i=1,__MASH__ do
 if (rnd()<0.03) cur=rnd({0,1,2,4,8,5,6,9,10})
 local b=cur
 if (rnd()<0.02) b|=32
 if (rnd()<0.01) b|=16
 __run(1,b,"mash")
 if (party and party>200) __run(1,32,"mash")
end
printh("@mash found "..found.." room "..(ry*3+rx))
"""


def run_pico8(home, cart, timeout=1800):
    """Runs `pico8 -x cart`, streaming stdout. PICO-8 waits forever after a
    syntax/runtime error in -x mode, so kill it as soon as one shows up."""
    import threading

    p = subprocess.Popen(
        [PICO8, "-home", home, "-x", cart], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1
    )
    timer = threading.Timer(timeout, p.kill)
    timer.start()
    out, errors = [], []
    try:
        for line in p.stdout:
            line = line.rstrip("\n")
            out.append(line)
            if not line.startswith("@") and re.search(r"error|attempt to|runtime", line, re.I):
                errors.append(line)
            elif errors:
                errors.append(line)  # the lines after an error show where
                if len(errors) > 4:
                    break
    finally:
        timer.cancel()
        if p.poll() is None:
            p.kill()
        p.wait()
    return out, errors


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "shots", "real"))
    ap.add_argument("--mash", type=int, default=3000)
    ap.add_argument("--cart", default=os.path.join(ROOT, "peekaboo_parade.p8"))
    ap.add_argument(
        "--max-cpu", type=float, default=0.45, help="fail if any frame uses more (0.5 = the whole 60fps budget)"
    )
    a = ap.parse_args(argv)
    os.makedirs(a.out, exist_ok=True)
    home = os.path.join(HERE, ".pico8home")
    os.makedirs(home, exist_ok=True)

    with open(a.cart, encoding="utf-8") as f:
        src = f.read()
    head, rest = src.split("__gfx__", 1)
    driver = DRIVER.replace("__SCRIPT__", SCRIPT.replace("__MASH__", str(a.mash)))
    test_cart = os.path.join(home, "realtest.p8")
    with open(test_cart, "w", encoding="utf-8") as f:
        f.write(head.rstrip("\n") + "\n" + driver + "\n__gfx__" + rest)

    out, errors = run_pico8(home, test_cart)
    shots, i = [], 0
    while i < len(out):
        line = out[i]
        if line.startswith("@shot "):
            name = line[6:].strip()
            rows = out[i + 1 : i + 129]
            pal_line = out[i + 129]
            spal = [int(v) for v in pal_line[5:].strip(",").split(",")]
            im = Image.new("RGB", (128, 128))
            px = []
            for row in rows:
                for k in range(64):
                    b = int(row[k * 2 : k * 2 + 2], 16)
                    px.append(b & 15)
                    px.append(b >> 4)
            im.putdata([PALETTE[spal[c] if spal[c] in PALETTE else c] for c in px])
            path = os.path.join(a.out, name + ".png")
            im.resize((384, 384), Image.NEAREST).save(path)
            shots.append(path)
            i += 130
            continue
        if line.startswith("@"):
            print(line[1:])
        i += 1
    print(f"{len(shots)} screenshots in {a.out}")
    if errors:
        print("ERRORS:")
        for e in errors:
            print("  ", e)
        return 1
    if not any(line.startswith("@done") for line in out):
        print("driver did not finish; last output:", out[-5:])
        return 1
    total = [float(line.split()[2]) for line in out if line.startswith("@cpu total")]
    if not total or total[0] > a.max_cpu:
        print(f"CPU over budget: {total} > {a.max_cpu}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
