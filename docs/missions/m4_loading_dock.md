# M4 — The Loading Dock (`m4_loading_dock`)

- **Chapter:** 1 — Training   **Difficulty:** 3 (Moderate)   **Par:** 62 ticks   **Fastest unseen:** 42 ticks
- **Learning outcome:** Equipment is a decision, not a skip button: spend the noisemaker where the guard's detour opens a window.
- **One-line skill:** Use a noisemaker to pull a guard off his route
- **Map:** 20x7, 1 guard(s), 0 camera(s). **Equipment/intel:** noisemaker x1
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, noise_radius=8, suspicion_threshold=3, throw_range=6

## Briefing
One guard watches the loading bay on the other side of the only door. You have one noisemaker: thrown at a spot within 6 tiles, it sends every guard within 8 tiles to investigate it. Use it to pull him away, or time the patrol yourself.

## Hint (shown only on request)
Press 'Throw noise', then tap a floor cell within 6 tiles: the guard walks over to check it, opening a window. You can also time him without it.

## Map
```
####################
#S......#.......T..#
#.......#..........#
#.......D..........#
#.......#..........#
#X......#..........#
####################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m4_loading_dock.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 42 ticks, 1 star(s), 14 actions
- **fastest unseen approach (3-star route)** — 42 ticks, 3 star(s), 13 actions
- **without: no noisemaker** — 52 ticks, 1 star(s), 16 actions

## Intended alternatives (`alt_bans`)
- no noisemaker — bans cells []; intended 3-star approach; best possible stars 3

## Known failure
- walk straight in → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 13 actions or fewer.
- **No Distractions** (`no_noisemaker`): Finish without throwing the noisemaker.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
