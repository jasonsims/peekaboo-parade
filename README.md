# Peekaboo Parade

A tiny top-down hide-and-seek game for PICO-8, made for kids around age 5.

Walk around a little 3×3 world. Nine animal friends are hiding in bushes,
tall grass, snowdrifts and sandcastles. Bump into a hiding spot to look inside.
When you find a friend it pops out, gives you stars, and joins the parade that
follows you around. Find all nine for fireworks.

**[▶ Play it in your browser](https://jasonsims.github.io/peekaboo-parade/)**
(works on phones and tablets too, nothing to install)

![Finding the puppy, the parade growing, and the fireworks at the end](shots/demo.gif)

A recorded playthrough of the whole game (by the test bot) is in [`shots/demo.mp4`](shots/demo.mp4).

## Play it

**In your browser:** <https://jasonsims.github.io/peekaboo-parade/>. Nothing to
install, and it works on phones and tablets too.

The carts (`peekaboo_parade.p8` and the cartridge image
`peekaboo_parade.p8.png`) are on the repo's **Releases** page. Version tags
(`v1.0.0`…) are full releases, and the newest is marked **Latest**. Every merge
to `master` also publishes a prerelease `pre-<n>` with notes on what changed.

In PICO-8 (0.2.5 or newer, tested on 0.2.7):

```
load peekaboo_parade.p8
run
```

or from a terminal: `tools/play.sh` (builds, then opens it in PICO-8).

To play in a browser without installing anything, open
[pico-8-edu.com](https://www.pico-8-edu.com), drag the `.p8.png` (or `.p8`) onto
the page (or type `load` and pick the file), then type `run`. If you move the
`.p8.png` to a phone, use "Save to Files", not Photos (Photos can re-compress it
and break the cart).

| | |
|---|---|
| **Arrows / d-pad** | walk. Walking *into* a bush, haystack or snowman looks inside it |
| **❎ or 🅾️ (X / Z)** | call out "where are you?". If a friend is hiding in this area, it answers with its voice and its spot wiggles. If nobody's hiding here, your parade sings, one friend after another, and an arrow points to an area where someone still is |
| **Up into the house's door** | go inside to play: kick the ball, and walk up to the mirror (or call in front of it) to change your onesie colour. The game remembers it. Out through the doorway at the bottom |
| **Any button** | start (on the title screen) |
| **Pause menu** | music on/off |

There's no way to lose: no timer, no enemies, no game over.

### Tips for grown-ups
* The first friend (the puppy) is right next to you at the start, with its tail
  sticking out of the bush. Let your child find it alone. That one find teaches
  the whole game.
* Spots that are hiding a friend **wiggle**, more often the closer you get
  (warmer/colder). Sometimes ears **peek out**.
* Sparkles mark spots you haven't checked yet.
* If nobody's found for 40 seconds, the friend in this area calls out on its own,
  or an arrow points to the next area with someone still hiding.
* Hiding places are shuffled every game.

## The world

```
 FOREST (fox)     MEADOW (bunny)       SNOWY HILL (penguin)
 POND (duck)      HOME (puppy)         ORCHARD (kitty)
 BEACH (turtle)   FARM GARDEN (piggy)  MUSHROOM WOOD at dusk (owl)
```

The research and game-loop workshop behind the design is in [DESIGN.md](DESIGN.md).

## Working on it

The `.p8` is **built** from readable sources, so art, map, sound and code can all be
edited as text and diffed:

```
src/sprites.txt   pixel art, one hex colour per pixel ('.' = transparent)
src/rooms.txt     the 9 rooms as 8x8 grids of 16px tiles + hiding spots
src/audio.txt     sound effects and music as note names
src/game.lua      the game; sprite and sfx names get swapped for numbers
tools/build.py    packs everything into peekaboo_parade.p8
```

```
tools/setup.sh      # once: python venv with pinned tools + shrinko8 at a pinned commit
tools/make.sh       # build, refresh the label, export carts to dist/, lint, test
tools/lint.sh       # lint only (--fix applies ruff's safe fixes and formatting)
tools/play.sh       # build and open in PICO-8
tools/web.sh        # export the browser version to dist/web/ (--publish: push it to GitHub Pages)
tools/itch.sh       # export itch.io builds to dist/itch/ (--push user/game: upload them with butler)
```

The browser version and the itch.io builds need the real PICO-8 to export, so
CI can't update them. Run `tools/web.sh --publish` (and `tools/itch.sh --push`)
after changing the game. [docs/publishing.md](docs/publishing.md) covers every
place the game is published and how to update each one.

Commit the rebuilt `peekaboo_parade.p8` with your source changes: CI fails if it
doesn't match `src/`.

> If you edit sprites or the map in PICO-8's built-in editors, the next
> `build.py` will overwrite those edits. Either keep editing the text sources,
> or stop using the build and treat the `.p8` as the source from then on.

### Tests

`tools/.venv/bin/python -m pytest` (or `make.sh`) runs everything in `tests/`:

| file | what it checks |
|---|---|
| `test_game.py` | behaviours a child would notice, each pinned down after a bug: a found friend's voice isn't drowned out, holding the button can't skip the finale, the parade sings one voice at a time, counters wrap instead of overflowing… |
| `test_build.py` | the builder: world data checks, sprite colour swaps, sfx encoding, and that the cart lints clean and fits the token budget |
| `test_play.py` | every area and hiding spot is reachable, a bot can find everyone and start a new game, and random button mashing can't crash it, trap the player or leak particles |
| `test_real_pico8.py` | runs in the real PICO-8 and fails on errors or a frame over the CPU budget. Skipped when `pico8` isn't installed (as in CI, since PICO-8 is commercial) |

### Testing in real PICO-8

`tools/realpico.py` runs the cart in the real PICO-8 (`pico8 -x`, headless). It
appends a driver that fakes `btn()`/`btnp()`, plays a scripted tour (title,
finding the puppy, calling, a room scroll, the night woods, the finale),
dumps real screen memory to `shots/real/`, mashes buttons randomly for a while,
and reports the CPU meter for each scene.

CPU at 60fps (`stat(1)`, where 0.5 is the whole budget): normal play about
0.25 (50%), button mashing about 0.33, worst case 0.41 (83%) during the
fireworks with the end card up in the night woods. PICO-8's CPU meter is
deterministic, so this holds on every device.

### Testing without PICO-8

`tools/pico.py` runs the cart headlessly, no PICO-8 needed. The cart's Lua runs in **z8lua** (the
real PICO-8 dialect with 16.16 fixed-point maths, via `lupaz8`), with the drawing
and input API reimplemented in `tools/pico_api.lua`. It's not an emulator: there's
no sound, no CPU limit, and circles are approximate. But it catches logic bugs
and renders real frames.

| tool | what it does |
|---|---|
| `autoplay.py --check` | flood-fills the world and fails if any spot or area can't be reached |
| `autoplay.py --seed N [--empty] [--call] [--video x.mp4]` | a bot plays the whole game to the fireworks (and can record it) |
| `fuzz.py [frames] [seed]` | "5-year-old" monkey test: random walking and button mashing |
| `scenes.py` | screenshots of specific moments for reviewing visuals (call, hint arrow, scroll, party…) |
| `preview.py zoo/world` | sprite zoo with outlines, and a whole-world map |
| `label.py` | renders the title screen into the cart label (`src/label.txt`) |

Budget right now: **7121 / 8192 tokens**.

## Ideas for next
* Test it with an actual 5-year-old. That matters more than anything else here.
* A "favourite friend" who leads the parade, or a camera button that saves a parade photo.
* The parade marching into the house at the end.
* A second, night-time world with the same friends hiding in new places.

## License

[CC BY-NC-SA 4.0](LICENSE), the usual license for PICO-8 carts: play it, share
it and remix it, as long as you give credit, don't use it commercially, and
share remixes under the same terms.
