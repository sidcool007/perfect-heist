# M11 — The Rooftop (`m7_rooftop`)

- **Chapter:** 3 — Master Heists   **Difficulty:** 5 (Very hard)   **Par:** 63 ticks   **Fastest unseen:** 57 ticks
- **Learning outcome:** Combine a camera, a guard loop and a noisemaker: decide which problem the distraction solves and which the panel does.
- **One-line skill:** A camera, a guard loop and one noisemaker
- **Map:** 26x8, 1 guard(s), 1 camera(s). **Equipment/intel:** noisemaker x1, intel 1 point(s)
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, suspicion_threshold=3

## Briefing
The roof access is behind a locked door. A guard circles the plant room and a camera covers the key. You carry one noisemaker.

## Hint (shown only on request)
Use the noisemaker to pull the guard off the key row, then cross the camera's blind sweep or disable it at a panel.

## Map
```
##########################
#S....#..........#.......#
#.....#..........#.......#
#.....D....K.....L....T..#
#.....#..........#.......#
#.....#..........#.......#
#X....D..........D.......#
##########################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m7_rooftop.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 55 ticks, 1 star(s), 18 actions
- **fastest unseen approach (3-star route)** — 57 ticks, 3 star(s), 10 actions
- **without: no upper door** — 57 ticks, 1 star(s), 11 actions
- **without: no lower-right camera panel** — 55 ticks, 1 star(s), 15 actions

## Intended alternatives (`alt_bans`)
- no upper door — bans cells [[6, 3]]; intended 3-star approach; best possible stars 3
- no lower-right camera panel — bans cells [[9, 4]]; intended 3-star approach; best possible stars 3

## Known failure
- walk straight to the target → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 10 actions or fewer.
- **Hands Off the Panel** (`no_camera_disabled`): Finish without disabling any camera.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
