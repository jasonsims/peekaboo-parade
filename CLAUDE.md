# Peekaboo Parade

A PICO-8 top-down hide-and-seek game for young kids (roughly 4 to 6). You
explore a 3×3 world, find 9 hidden animals, and they follow you in a parade. The research and design rationale is in DESIGN.md; how to play is in
README.md.

## Layout and workflow

- `src/` is the source of truth: `game.lua` (code), `sprites.txt` (pixel art as
  hex text), `rooms.txt` (the 9 rooms), `audio.txt` (sfx/music as note names),
  `label.txt` (cart label).
- `tools/build.py` packs `src/` into `peekaboo_parade.p8`, a build artifact
  (gitignored, never hand-edited). The tools that use it build it first.
- In `game.lua`, `@name` becomes a sprite number, `$name` an sfx number, and
  `@@spots`/`@@rooms` generated data (all done by `build.py`).
- `tools/setup.sh` once, then `tools/make.sh` (build + label + `dist/` carts +
  lint + tests), `tools/lint.sh [--fix]`, `tools/play.sh` (open in PICO-8).
- `tools/web.sh --publish` exports the web player with real PICO-8 and pushes
  it to the `gh-pages` branch (GitHub Pages, the repo's homepage). CI can't run
  it, so after a game change the published page stays stale until someone runs
  it locally. itch.io gets the same export:
  `butler push dist/web <user>/peekaboo-parade:html5`.
- Conventional commits (`feat:`, `fix:`, `test:`, `docs:`, `ci:`, `chore:`…).
  Default branch is `master`. Every push to `master` that passes CI publishes a
  prerelease `pre-<run>` with the carts and git-cliff notes (`cliff.toml`).
  Pushing a `v*` tag publishes a full release (marked Latest) whose notes cover
  everything since the previous `v*` tag.
- Keep history clean: one commit per logical unit of work. A bug found in
  review or testing of work that isn't pushed yet gets folded into that work's
  commit (`git commit --fixup` + `git rebase --autosquash`, or `--amend`), not
  added as a `fix:` on top. A separate commit is for a separate change (an
  unrelated or pre-existing bug, a tooling change). Never rewrite what's already
  on `master`: once pushed, a follow-up is its own commit.
- Write each commit message for a first-time reader: what the change does
  and why, as it stands in the final diff. Not a log of how it got there (no
  "added X, fixed Y, couldn't do Z, addressed review feedback").

## Testing

- `pytest` (`tests/`). The headless harness (`tools/pico.py` + `pico_api.lua`)
  runs the cart's Lua in z8lua (real PICO-8 dialect + fixed-point maths) with a
  reimplemented drawing/input API. It's the only runtime available in CI.
- `tests/test_real_pico8.py` / `tools/realpico.py` drive the **real** PICO-8
  (`pico8 -x`) when it's on PATH: scripted input, screen dumps, CPU meter.
  PICO-8 0.2.7 is installed locally at `~/.local/opt/pico-8`. It's commercial,
  so never in CI.
- Harness tools: `autoplay.py --check` (reachability flood-fill),
  `autoplay.py --seed N [--video x.mp4]` (a bot plays to the end), `fuzz.py`
  (random button mashing), `scenes.py` (screenshots of set moments),
  `preview.py zoo|world out.png` (sprite sheet / whole-world map, e.g.
  `shots/world.png`), `label.py` (renders the title into `src/label.txt`).
- Behaviour bugs get a regression test in `tests/test_game.py`.
- Audio has never been heard by a person. Tests only check which sfx play on
  which channel.

## PICO-8 constraints and gotchas

- Budgets: 8192 tokens (`test_build.py` fails over it; `shrinko8.py
  peekaboo_parade.p8 --count` shows usage). CPU: the game runs at 60fps
  (`_update60`); keep `stat(1)` ≤ 0.45 in realpico (0.5 = the full 60fps
  frame), which `test_real_pico8.py` enforces. The worst case is the finale in
  the night woods.
- Real PICO-8 rejects `if (c) return a return b` on one line, which z8lua
  accepts. In `-x` mode a syntax error makes PICO-8 hang. Avoid nested or
  multi-return short-ifs.
- Numbers are 16.16 fixed point and overflow at 32767: frame-ish counters wrap
  at `0x7080` (28800, divisible by every period used). Distances are computed
  in scaled units (`dist()`).
- Palette: the display palette swaps `[11]=139, [3]=131` (softer greens). Reset
  the draw palette with `pal(idpal)`, never bare `pal()` mid-frame.
- Sound: `music(n,0,3)` reserves channels 0-1. Voices play on channel 3,
  calls/jingles on 2. `build.py` sets each short sfx's LEN so it frees its
  channel after its last note.
- Lowercase only in code/strings (uppercase is PICO-8's alternate glyph set).
- Lint: shrinko8 `--lint`. Game state globals are set in `new_game()` /
  `enter_room()`, which carry `--$lint: func::_init` hints.
- Map: rooms are 8×8 metatiles (16px). Exits are rows/cols 3-4 of each edge, and
  room edges are solid everywhere else. Hiding spots only block their lower
  part, so you can walk behind them. `tests/test_play.py` checks reachability.

## Decisions so far

- Name: "Peekaboo Parade". Hero: a kid in a blue dino onesie with yellow spikes,
  whose call pose is both arms up. Rejected options: a super kid and a raincoat
  explorer (`docs/alt_heroes.py`).
- No fail state, no timer, no enemies. Any button starts. Searching is walking
  into a spot. ❎/🅾️ calls out (a hidden friend answers; otherwise the parade
  sings and an arrow points onward). Stars are the points (10 per friend, 2 per
  empty spot).
- The puppy in the bush next to the start (tail sticking out) is the tutorial
  for the first 3 times it's found (count saved in `dget(1)`). After that it
  hides at any of home's spots, tail still out. Hiding places
  are reshuffled every game. Play-again needs a fresh button press after the
  end card is up.
- Water is swimmable (the kid and parade sink to the waist). Same speed as
  walking: the parade spaces itself by frames, so slower wading bunches it. Chosen over a raft: no new state, and the parade follows for free.
- Tooling: ruff (Python), shellcheck, actionlint, shrinko8 (PICO-8 Lua; no
  formatter understands PICO-8 syntax). Versions are pinned in
  `tools/requirements.txt` and shrinko8 by commit in `tools/setup.sh`.
