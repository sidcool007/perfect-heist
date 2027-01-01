# M7 — Control Room (`m9_control_room`)

- **Chapter:** 2 — Advanced   **Difficulty:** 3 (Moderate)   **Par:** 63 ticks   **Fastest unseen:** 57 ticks
- **Learning outcome:** Two cameras at once: choose the one worth a panel trip and time your crossing of the other.
- **One-line skill:** Two cameras, one guard, and whose panel to use
- **Map:** 24x7, 1 guard(s), 2 camera(s). **Equipment/intel:** intel 1 point(s)
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, suspicion_threshold=3

## Briefing
Two cameras watch the control room and a guard sweeps the corridor. Each camera has its own panel; the keycard lies between them.

## Hint (shown only on request)
You cannot disable both cameras cheaply: time one, disable the other, and let the guard's loop decide which.

## Map
```
########################
#S.....#.........#.....#
#......#.........#.....#
#......D....K....L..T..#
#......#.........#.....#
#X.....D.........D.....#
########################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m9_control_room.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 53 ticks, 1 star(s), 19 actions
- **fastest unseen approach (3-star route)** — 57 ticks, 3 star(s), 21 actions
- **without: no upper door** — 53 ticks, 1 star(s), 17 actions
- **without: no lower door** — 55 ticks, 1 star(s), 19 actions

## Intended alternatives (`alt_bans`)
- no upper door — bans cells [[7, 3]]; intended 3-star approach; best possible stars 3
- no lower door — bans cells [[7, 5]]; intended 3-star approach; best possible stars 3

## Known failure
- walk straight to the target → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 17 actions or fewer.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
