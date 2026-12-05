# Publishing

Where the game lives, and how to update each place after a change. Each one
needs the real PICO-8, so none of this runs in CI.

| where | who finds it there | update with |
|---|---|---|
| GitHub Pages (`jasonsims.github.io/peekaboo-parade`) | people following a link from the repo | `tools/web.sh --publish` |
| GitHub Releases | people who already own PICO-8 | automatic: push a `v*` tag |
| itch.io | parents browsing for kids' games, game-jam and pixel-art crowds | `tools/itch.sh --push <user>/peekaboo-parade` |
| Lexaloffle BBS | PICO-8 players, and **SPLORE** (the cart browser built into PICO-8) | upload the `.p8.png` by hand, see below |

## GitHub

Link previews (chat apps, social sites) use the repo's social preview image.
Upload `shots/social.png` once under **Settings → General → Social preview**
(GitHub has no API for it).

## itch.io

### One-time setup

1. Install [butler](https://itch.io/docs/butler/installing.html) and run
   `butler login`.
2. Create the project at <https://itch.io/game/new> using the page text below.
   Save it as a **draft** first.
3. Run `tools/itch.sh --push <your-itch-user>/peekaboo-parade`. It exports
   everything to `dist/itch/` and pushes six channels: `html5`, `windows`,
   `mac`, `linux`, `raspi`, `pico8-cart`.
4. Back on the edit page, under **Uploads**, tick *"This file will be played in
   the browser"* on the `html5` upload and set the platform on each download.
   butler remembers both for later pushes.
5. Set it to **Public**.

After that, `tools/itch.sh --push <user>/peekaboo-parade` updates every
channel, and players get the new version.

### Page settings

- **Kind of project:** HTML
- **Classification:** Games. **Release status:** Released
- **Pricing:** "$0 or donate" with a small suggested donation (say $2).
  Everyone still plays for free in the browser, with no paywall or nag. See
  [Donations](#donations).
- **Embed options:** click to launch in fullscreen *off*; viewport about
  **580 × 540** (PICO-8's player with its touch buttons; nudge it if the page
  crops the buttons). Tick **Mobile friendly** (landscape and portrait) and
  **Fullscreen button**.
- **Genre:** Adventure
- **Tags:** `pico-8`, `kids`, `family-friendly`, `cute`, `animals`,
  `hide-and-seek`, `pixel-art`, `relaxing`, `short`, `singleplayer`
- **Made with:** PICO-8
- **Inputs:** Keyboard, Gamepad, Touchscreen
- **Cover image:** 630 × 500. Crop from `shots/label.png` or a frame of the
  demo, with the hero and two or three friends in it
- **Screenshots:** a few frames of `shots/demo.mp4`, plus `shots/demo.gif`
- **Community:** Comments

### Page text

> **Peekaboo Parade** is a gentle hide-and-seek game for little kids (about
> 4 to 6) and the grown-ups playing with them.
>
> Nine animal friends are hiding all over a tiny world: in bushes, tall grass,
> snowdrifts and sandcastles. Walk into a hiding spot to peek inside. When you
> find a friend it pops out and joins the parade that follows you around. Find
> all nine for fireworks!
>
> - No reading needed, no timer, no enemies, no way to lose
> - Press the button to call "where are you?" and hear who's hiding nearby
> - Hiding spots wiggle when you're getting warm
> - Hiding places shuffle every game
> - Pop into the house to kick a ball and change your onesie colour in the
>   mirror
>
> **Controls:** arrows or d-pad to walk, ❎/🅾️ (X/Z) to call out. On a phone
> or tablet, use the on-screen buttons.
>
> **Tip for grown-ups:** the puppy right next to the start has its tail
> sticking out of the bush. Let your child find that one alone. It teaches the
> whole game.
>
> Made with PICO-8. Source, design notes and tests:
> https://github.com/jasonsims/peekaboo-parade (CC BY-NC-SA 4.0)

## Lexaloffle BBS (and SPLORE)

Carts posted to the BBS show up in SPLORE inside every copy of PICO-8, which
is where most PICO-8 players find new games.

1. Log in at <https://www.lexaloffle.com/bbs/> and go to **Submit** →
   upload `dist/peekaboo_parade.p8.png` (made by `tools/make.sh`).
2. Post it in **Cartridges** (not Work in Progress), with the page text above
   and the GIF.
3. To update it later, upload the new `.p8.png` and edit the post to point at
   the new cart. SPLORE picks up the change.

## Donations

The game stays free. Donations are optional tips, offered only to grown-ups
on the web pages, never inside the game: it's for small kids, so nothing in
the cart asks for money or links out.

The CC BY-NC-SA license limits what *other people* can do with the game. As
the copyright holder you can still take tips (or sell it) yourself.

- **itch.io:** pricing "$0 or donate". Before tips can be paid out, itch asks
  for payout details and a tax form (Edit account → Payouts). Under **Revenue
  sharing** you choose itch's cut (10% by default, and it can be 0%).
- **GitHub "Sponsor" button:** add `.github/FUNDING.yml` once there's
  somewhere to send people, for example:

  ```yaml
  # any or all of these
  github: jasonsims            # needs GitHub Sponsors (apply at github.com/sponsors)
  ko_fi: <your-ko-fi-name>     # quickest to set up
  custom: ["https://<itch-user>.itch.io/peekaboo-parade"]
  ```

- **README and itch page:** one quiet line at the end, e.g. *"Peekaboo Parade
  is free. If your family enjoyed it, you can leave a tip on itch.io."* Add
  it once the itch page is live, so the link works.

## Other places worth a post

- r/pico8 on Reddit, with `shots/demo.gif`.
- The PICO-8 Discord's showcase channel.
- Parenting or "games for young kids" communities. Link the browser version:
  it works on a phone or tablet with nothing to install.
