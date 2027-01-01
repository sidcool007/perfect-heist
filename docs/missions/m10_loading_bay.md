# M9 — Loading Bay (`m10_loading_bay`)

- **Chapter:** 2 — Advanced   **Difficulty:** 4 (Hard)   **Par:** 60 ticks   **Fastest unseen:** 52 ticks
- **Learning outcome:** Spend a single noisemaker and a single intel point where they buy the most: against two guards, order matters.
- **One-line skill:** Two guards and a distraction you must spend well
- **Map:** 24x7, 2 guard(s), 0 camera(s). **Equipment/intel:** noisemaker x1, intel 1 point(s)
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, suspicion_threshold=3

## Briefing
Two guards share the loading bay. The keycard is in the middle hall; the strongbox is behind the locked door. One noisemaker, one intel point.

## Hint (shown only on request)
Throw the noisemaker so that one guard's detour leaves the other's loop exposed for exactly long enough.

## Map
```
########################
#S.....#..........#....#
#......#..........#....#
#......D....K.....L.T..#
#......#..........#....#
#X.....D..........D....#
########################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m10_loading_bay.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 47 ticks, 1 star(s), 12 actions
- **fastest unseen approach (3-star route)** — 52 ticks, 3 star(s), 13 actions
- **without: no upper door** — 50 ticks, 1 star(s), 11 actions

## Intended alternatives (`alt_bans`)
- no upper door — bans cells [[7, 3]]; intended 3-star approach; best possible stars 3
- no lower door — bans cells [[7, 5]]; intended 3-star approach; best possible stars 3

## Known failure
- walk straight to the target → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 11 actions or fewer.
- **Never Idle** (`no_waiting`): Finish without using WAIT.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
