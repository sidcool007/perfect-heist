# M3 — Back Office (`m2_back_office`)

- **Chapter:** 1 — Training   **Difficulty:** 2 (Moderate)   **Par:** 50 ticks   **Fastest unseen:** 44 ticks
- **Learning outcome:** Cameras and their panels: disable a camera at its panel, or accept the risk of crossing its sweep.
- **One-line skill:** Disable a camera at its panel, or time its sweep
- **Map:** 22x8, 1 guard(s), 1 camera(s). **Equipment/intel:** none
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, suspicion_threshold=3

## Briefing
The server room is behind a locked door. A keycard is in the office. A camera covers the office and a guard walks the corridor. A panel in the lobby controls the camera.

## Hint (shown only on request)
Grab the keycard (KEY) to open the locked red door. The camera sweeps the office: disable it at its panel (P), or slip through while it looks at the wall. A second panel sits in the key room: reach it while the camera looks at the wall.

## Map
```
######################
#S....#K....#........#
#.....#.....#........#
#.....D.....L...T....#
#.....#.....#........#
###.#####.############
#X...................#
######################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m2_back_office.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 44 ticks, 1 star(s), 17 actions
- **fastest unseen approach (3-star route)** — 44 ticks, 3 star(s), 16 actions
- **without: no lobby panel** — 44 ticks, 1 star(s), 19 actions
- **without: no key-room panel** — 44 ticks, 3 star(s), 17 actions
- **without: no camera panel at all (timing only)** — 49 ticks, 1 star(s), 26 actions
- **without: no lobby-office door** — 54 ticks, 1 star(s), 18 actions

## Intended alternatives (`alt_bans`)
- no lobby panel — bans cells [[5, 1]]; intended 3-star approach; best possible stars 3
- no key-room panel — bans cells [[8, 1]]; intended 3-star approach; best possible stars 3
- no camera panel at all (timing only) — bans cells [[5, 1], [8, 1]]; fallback approach; best possible stars 1
- no lobby-office door — bans cells [[6, 3]]; fallback approach; best possible stars 2

## Known failure
- rush straight in → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 16 actions or fewer.
- **Hands Off the Panel** (`no_camera_disabled`): Finish without disabling any camera.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
