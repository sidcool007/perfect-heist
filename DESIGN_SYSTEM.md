# Perfect Heist — Design System ("Blueprint noir")

A heist planned on an architect's drafting table, in the dark. The code is the source of truth: `src/ui/style.gd` (tokens, theme), `src/ui/art.gd` (icons + sprites),
`src/ui/title_screen.gd`, `case_board.gd`, `map_thumb.gd`, `confetti.gd`, and `board.gd` (in-game art). Everything is vector/procedural: no bitmap art assets to license.

## Principles
1. **One action per screen.** The amber "key" button is the single primary action (PLAY/CONTINUE, EXECUTE, START PLANNING, NEXT CASE, INVESTIGATE).
2. **Light = amber.** Guards, spotlights, rewards and actions are amber; blueprint structure is cyan. Red/green appear *only* for danger/success and are **always paired with a shape or words** (tick/cross icons, `X`/`OK` prefixes, `!`/`?` badges, hatching on cones).
3. **Show consequences.** Live route projection, a red breakpoint marker, a plain-language debrief, a stamped verdict.
4. **Motion has meaning and is optional.** Press squish, fades, sheet rise, stamp slam, star pops, confetti, guard turning and gliding all stop under **Reduce motion** (`Style.reduce_motion`).
5. **Touch first.** 72 px floor (buttons 80), enforced by the layout audit over 155 screens/sheets × 5 viewport/scale configurations.

## Tokens
| Token | Value | Use |
|---|---|---|
| INK / INK_2 | `#0a1020` / `#0e1830` | backgrounds, insets |
| PANEL / PANEL_2 | `#121c33` / `#1a2847` | sheets / raised controls |
| LINE | `#2c4270` | borders, blueprint grid |
| CYAN (CYAN_DIM) | `#4fd8e6` (`#2b7f8c`) | dominant colour: structure, icons, headings |
| AMBER (HI / DK) | `#ffb938` (`#ffcf6e` / `#b87a0a`) | primary actions, guards' light, stars, numbers |
| RED / GREEN | `#ff5468` / `#3ddc97` | danger / success, never alone |
| TEXT / TEXT_DIM | `#eaf2ff` / `#9db0cf` | body / secondary |
| PAPER (INK, DIM) | `#e9dfc8` (`#1d1a14`, `#5a5240`) | case-file cards |
Radii 10 (controls) / 14–16 (panels). Spacing grid 8 px. Contrast of every text/graphic pair is computed and asserted (`accessibility_suite`, 37 pairs).

## Type (both SIL OFL 1.1, bundled in `assets/fonts/`)
**Bebas Neue** — display: titles, buttons, numbers, stamps. **Barlow** (Medium/SemiBold) — body. Two families only.

## Components (theme type variations)
`Button` (secondary slate key) · `Primary` (amber key, display face) · `Tool` (icon over label) · `Ghost` · `Card` (manila case file) · slider (timeline with amber thumb) · toggles (rounded square + tick) · panels.

## Icons and sprites (`Art`)
~30 line icons and 11 board sprites authored as SVG strings, rasterised at the exact pixel size needed and cached. Tested: every one yields real pixels; icon colour is themeable.

## Screens
* **Title**: animated blueprint heist (patrolling guard + searchlight, sneaking burglar, dust), logo lockup scaled to screen height, PLAY/CONTINUE, CASE FILES.
* **Case files**: manila cards with a blueprint thumbnail of the real map, star stamps, state chips (NEW / PLAN SAVED / CLEARED / LOCKED).
* **HUD**: back, `CASE 03  BACK OFFICE` title, live route chip, Brief / Steps / **EXECUTE**; timeline; icon tool palette; run controls with a play/pause key that shows what it will do.
* **Board**: blueprint walls with cyan edges and depth lips, sprites for every actor and item, spotlight cones with crisp edges and range fade (still hatched), the *actual walked path* as a glowing route.
* **Mission report**: ESCAPED / COMPROMISED rubber stamp, earned stars, step count, icon checklist, plain-language "what happened", key moments; confetti on 3★; shake + vibration on failure.
