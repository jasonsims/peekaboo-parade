# Peekaboo Parade — design notes

A tiny top-down explore-and-find game for ~5 year olds. You wander a 3×3 world,
find animals hiding in bushes, logs and snowdrifts, and each one you find joins
a parade that follows you around. Stars are the points.

---

## 1. What the research says about this age group

| Finding | Source | What it means for this game |
|---|---|---|
| Preschoolers can't read instructions. They rely on visual and audio cues. Audio should be paired with visuals. | 4–5 y/o player deck (Scribd); Sago Sago ships apps with no text or voiceover | No text needed to play. Every cue is a picture + a sound. Text is only an extra for the grown-up. |
| A 5-year-old holds roughly **4 items** in working memory and can count to about 10. | Information-processing notes (bookdown, Yuen) | Show progress as **pictures** (a row of animal faces that fill in), not a number to remember. Keep the count to 9 friends. |
| Attention lasts about **10–15 min** on an engaging task. | Studycat parenting guide (rough guide) | A full run should take 5–10 minutes, then end with a big celebration. Quick replay. |
| Kids 4–7 have trouble filtering background sound from target sounds, especially in a similar pitch range. | bookdown (auditory processing) | Music stays soft and low in the mix. Animal calls are short, loud, and in a different register. Music can be switched off from the pause menu. |
| A big fun problem: **the game takes control away for too long** while the child wants to keep playing. (Too-hard challenges fade with practice. This one doesn't.) | Barendregt et al., IJHCS 2006 | Never freeze the player. Reveals, star bursts and room scrolls are all short (≤0.5 s of lost input) and the child can keep walking during reveals. |
| Design for **quick or accidental success** and for a wide range of abilities. | *Designing Games for Children* (Gross), Ch.16 | Bumping into anything does something nice. Mashing buttons is rewarded, never punished. |
| Targets should be large and far apart. Replace precise actions with simple ones. | Usability heuristics catalogue (MDPI 2025) | 16×16 characters, generous hitboxes, corner sliding so you never snag on a tree. Searching = walking into a bush. |
| Toca Boca / Sago Sago: "make **toys**, not games". No timers, no high scores, no game over. | Toca Boca design interviews; Common Sense Media | No enemies, no timer, no fail state. The parade itself is a toy: press the button and everyone sings. |
| Preschoolers prefer a moving creature main character, fantasy elements, bright colors, and **in-game gifts**. | Callaghan & Reich 2022; preschool game-preference study | Bright PICO-8 palette, lots of animated life, a star "gift" for every action. |
| Hide-and-seek and lift-the-flap books (*Where's Spot?*) work because of the **reveal**: anticipation, then surprise. Wrong flaps are funny, not failures. | Object-permanence / peekaboo play literature | Every hiding spot pays out. Empty spots let out a butterfly or a bird, or drop a couple of stars. Only one spot per area hides the friend. |

The gap: there isn't much hard research on *fun* for 5-year-olds specifically.
Most of the literature is small qualitative studies, so the points above are
principles rather than laws. Real testing with a 5-year-old is the step that matters.

## 2. Design pillars

1. **Never wrong, only "not yet."** Nothing punishes. No fail state, no timer, no enemies.
2. **One verb per input.** D-pad walks *and* searches (walk into a bush). Any button **calls out** ("where are you?").
3. **Every touch answers back.** Bushes wiggle, flowers puff petals, water splashes, animals sing.
4. **Progress you can see.** A row of faces fills in. The parade gets longer. The star count goes up with a rising blip.
5. **Short and sweet.** Nine friends, nine areas, about 5–10 minutes, then a party.

## 3. The game loop

### Moment to moment (seconds)
```
 walk ──► notice a wiggle / peeking ears ──► walk into the spot
   ▲                                              │
   │                         ┌────────────────────┴───────────────┐
   │                    friend!                            surprise!
   │         (pop-up, "!", own voice, 10 stars,     (butterfly / bird / flowers,
   │          hearts, joins the parade)                 2 stars, little jingle)
   └──────────────────────────┴────────────────────────────────────┘
```

### Hide-and-seek tells (how a 5-year-old finds things without reading)
* **Wiggle:** a spot with a friend inside shakes now and then. **Warmer/colder:**
  the closer you are, the more often it wiggles.
* **Peek:** now and then the friend's ears or head pop up over the spot and duck back down.
* **Call (any button):** the child "calls out". Music notes come out of the player,
  and if a friend is hiding in this area it **answers with its own voice**: the spot
  jumps and a ♪ floats up. If the area is already done, an arrow at the screen edge
  points toward a room where someone is still hiding.
* **Patience hint:** after ~40 s without a find, the same arrow appears on its own.

### Area loop (minutes)
Each of the 8 outer areas has a theme and 3 hiding spots. Which spot holds the
friend is **shuffled every game**, so replays are new hide-and-seek rounds and
the child can't just memorise the answers.

Every area has a path (a boardwalk on the beach) running through it to each of
its exits. Playtesting showed that a gap in the tree wall alone isn't enough: a
child would wander a room without finding the way out. The path is the "road"
to follow.

### The house (a place to play)
Asked what would make the game better, the playtester said "going into the
house", and that he'd "play" in there. Walking up into the front door at home
goes inside, a room of its own (not part of the 3×3 map). The friends wait on
the doorstep so it isn't crowded, and follow again on the way out. Inside there
is no searching, just toys: a ball to kick around, and a mirror that changes
the onesie colour (blue, green, pink, red, purple) when you walk up to it or
call in front of it. The colour is saved on the cart, so it's still yours next
time, title screen included. The door stays shut once all nine are found,
because the party happens outside.

### Session loop
Title → home (tutorial puppy) → explore → find all 9 → fireworks + fanfare
→ "You found everyone!" card with the star total → any button = new shuffled game.

### Onboarding without words
The first friend (Puppy) is hidden in a bush **right next to where you start**,
with its tail sticking out and the bush wiggling a lot. The first thing a child
does is press arrows. Walking into the bush teaches the whole game in about
3 seconds: wiggle means look there, bump means search, the friend follows you,
and you get stars.

Once the puppy has been found 3 times (saved on the cart), it stops waiting in
that bush and hides at random in one of home's three spots, like everyone else.
Its tail still sticks out, so it stays the easy one.

## 4. World (3×3)

```
 ┌──────────────┬──────────────┬──────────────┐
 │ FOREST       │ MEADOW       │ SNOWY HILL   │
 │ fox          │ bunny        │ penguin      │
 │ log/stump/bush│ tall grass  │ snowdrift/   │
 │              │              │ snowman      │
 ├──────────────┼──────────────┼──────────────┤
 │ POND         │ HOME         │ ORCHARD      │
 │ duck         │ puppy        │ kitty        │
 │ reeds/rock   │ bushes/basket│ basket/crate │
 ├──────────────┼──────────────┼──────────────┤
 │ BEACH        │ FARM GARDEN  │ MUSHROOM WOOD│
 │ turtle       │ piggy        │ owl          │
 │ sandcastle   │ haystack/mud │ mushrooms    │
 └──────────────┴──────────────┴──────────────┘
```
Every area connects to all its neighbours, so you can't get stuck or lost.
Areas change with Zelda-style scrolling screens (~0.5 s).

## 5. Points
* Friend found: **10 stars** burst out and fly to the counter one by one, each blip a note higher.
* Surprise spot: **2 stars**.
* A full game ends around **120 stars**. That's a big number to be proud of. The face row is the real goal display.

## 6. Visual direction (what PICO-8 can do)
* **128×128, 16 colours**, with some secret-palette swaps (`pal(c,128+n,1)`) for a softer, Game Boy Color-like look.
* **16×16 characters** built from four 8×8 sprites, so they read clearly at this size.
* **The hero** is a kid in a blue dinosaur onesie: yellow spikes over the hood and down the back, a little tail from the side, and a both-arms-up "yay!" for calling out and cheering. Blue and yellow stand out in every area, and the onesie makes him one of the animal gang.
* **Outline pass:** characters are drawn four times offset in black, then in colour. That gives a clean black outline so they pop off busy grass. Transparent "eye" pixels become black for free.
* **Depth:** tree canopies are redrawn *after* characters, so you walk behind treetops. Actors are y-sorted.
* **Palette cycling** for water shimmer. `fillp` dithered shadows under characters.
* **Ambient life per area:** butterflies (meadow), snowfall (hill), fireflies (mushroom wood), fish jumps (pond), waves (beach), falling leaves (forest), plus petals and dust puffs where you walk.
* **Juice:** squash-and-stretch hops, star bursts, hearts, confetti and fireworks.

## 7. Audio
* One soft looping tune, mixed low, toggled from the pause menu.
* Every animal has its own short voice (quack, oink, squeak, yip, hoo…), used when found and when it answers a call.
* Star blip climbs a scale, so ten stars sound like a little run up.
* Rustle, pop, whistle (call), room swoosh, and a fanfare for the finale.

## 8. Scope / later ideas
In this build: 9 areas, 9 friends, 24+ hiding spots, title, finale, replay shuffle.

Later, if testing goes well: a second "night" world, the parade marching into the
barn at the end, letting kids name a favourite friend to lead the parade, and a
two-player mode where a parent hides the animals.

## Sources
- [Callaghan & Reich — Applying a Developmental Lens to Educational Game Designs for Preschoolers](https://reacheveryreader.gse.harvard.edu/applying-a-developmental-lens-to-educational-game-designs-for-preschoolers)
- [Preschool game preferences study (Springer 2024)](https://link.springer.com/article/10.1007/s11042-024-19803-7)
- [Barendregt et al. — Identifying usability and fun problems in a computer game during first use and after some practice](https://research.tue.nl/nl/publications/identifying-usability-and-fun-problems-in-a-computer-game-during-/)
- [Barendregt & Bekker — design problems of adventure-like games for young children (ICEC 2004)](https://link.springer.com/content/pdf/10.1007/11555261_38.pdf)
- [Designing Games for Children — Best Practices chapter](https://www.oreilly.com/library/view/designing-games-for/9780415729178/xhtml/Ch016.xhtml)
- [Usability heuristics for young children's games (MDPI 2025)](https://www.mdpi.com/2414-4088/9/7/68)
- [Information processing in young children (Yuen)](https://bookdown.org/nathalieyuen/understanding-the-whole-child/information-processing.html)
- [Studycat — attention span at 5](https://studycat.com/blog/how-can-i-help-my-5-year-old-stay-focused-while-learning-at-home/)
- [Game design for 4–5 year old players (deck)](https://www.scribd.com/document/687300811/4-5-y-o-players)
- [The design process behind Toca Boca's apps](https://motionographer.com/2016/04/27/the-design-process-behind-toca-bocas-infectious-apps/)
- [Toca Boca — "toys, not games"](https://www.killscreen.com/secret-smart-kids-entertainment-give-them-toy-not-game/)
- [Sago Sago on developing for preschoolers](https://kidscreen.com/2015/04/09/sago-sago-dishes-on-developing-for-the-preschool-market)
- [Common Sense Media — Toca Boca apps](https://www.commonsensemedia.org/lists/best-toca-boca-apps)
