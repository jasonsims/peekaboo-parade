# Peekaboo Parade

A cozy hide-and-seek game for kids around 4 to 6, made with PICO-8.

Walk around a little 3×3 world. Nine animal friends are hiding in bushes,
tall grass, snowdrifts and sandcastles. Bump into a hiding spot to look inside.
When you find a friend it pops out, gives you stars, and joins the parade that
follows you around. Find all nine for fireworks.

No reading, no timer, no enemies, no way to lose.

![title](shots/label.png)

![Finding the puppy, the parade growing, and the fireworks at the end](shots/demo.gif)

A recorded playthrough of the whole game (by the test bot) is in [`shots/demo.mp4`](shots/demo.mp4).

## Play it

**In your browser:** <https://jasonsims.github.io/peekaboo-parade/>. Nothing to
install, and it works on phones and tablets too.

**On a Miyoo Mini** (tested on a Miyoo Mini+ with Onion OS): copy
`peekaboo_parade.p8.png` from the [Releases](https://github.com/jasonsims/peekaboo-parade/releases)
page into `Roms/PICO/` on the SD card. It shows up under PICO-8 in the games list.

**In PICO-8** (0.2.5 or newer): download `peekaboo_parade.p8` from
[Releases](https://github.com/jasonsims/peekaboo-parade/releases), then
`load peekaboo_parade.p8` and `run`.

| | |
|---|---|
| **Arrows / d-pad** | walk. Walking *into* a bush, haystack or snowman looks inside it. Walk into the pond or the sea to swim, and your parade swims along behind you |
| **❎ or 🅾️ (X / Z)** | call out "where are you?". If a friend is hiding in this area, it answers with its voice and its spot wiggles. If nobody's hiding here, your parade sings, one friend after another, and an arrow points to an area where someone still is |
| **Up into the house's door** | go inside to play: kick the ball, and walk up to the mirror (or call in front of it) to change your onesie colour. The game remembers it. Out through the doorway at the bottom |
| **Any button** | start (on the title screen) |
| **Pause menu** | music on/off |

### Tips for grown-ups
* The first friend is the puppy, hiding in the bush right next to you at the
  start with its tail sticking out. Let your child find it alone: that one find
  teaches the whole game. After it's been found 3 times, the puppy hides
  somewhere new around home each game, but its tail still gives it away.
* Spots that are hiding a friend **wiggle**, more often the closer you get
  (warmer/colder). Sometimes ears **peek out**.
* Sparkles mark spots you haven't checked yet.
* If nobody's found for 40 seconds, the friend in this area calls out on its own,
  or an arrow points to the next area with someone still hiding.
* Hiding places are shuffled every game.

## The world

![the whole world map](shots/world.png)

```
 FOREST (fox)     MEADOW (bunny)       SNOWY HILL (penguin)
 POND (duck)      HOME (puppy)         ORCHARD (kitty)
 BEACH (turtle)   FARM GARDEN (piggy)  MUSHROOM WOOD at dusk (owl)
```

The research and design thinking behind it is in [DESIGN.md](DESIGN.md).

## How it's made

The cart is built from plain-text sources in `src/` (code, pixel art as hex,
rooms as grids, sounds as note names) by `tools/build.py`, and tested headlessly
in Python. Run `python3 tools/build.py` to make `peekaboo_parade.p8` from a
clone, or `tools/setup.sh` then `tools/make.sh` to build, lint and test.

## License

[CC BY-NC-SA 4.0](LICENSE), the usual license for PICO-8 carts: play it, share
it and remix it, as long as you give credit, don't use it commercially, and
share remixes under the same terms.
