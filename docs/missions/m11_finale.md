# M12 — The Finale (`m11_finale`)

- **Chapter:** 3 — Master Heists   **Difficulty:** 5 (Very hard)   **Par:** 70 ticks   **Fastest unseen:** 56 ticks
- **Learning outcome:** Plan the entire operation: two cameras, a guard and one distraction compete for your limited intel.
- **One-line skill:** Everything at once: two cameras, a guard, a noisemaker
- **Map:** 26x7, 1 guard(s), 2 camera(s). **Equipment/intel:** noisemaker x1, intel 1 point(s)
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, suspicion_threshold=3

## Briefing
The last job. Two cameras cover the halls, a guard loops the vault antechamber, and you have one noisemaker and one intel point.

## Hint (shown only on request)
Pick which camera to switch off and which to time; the noisemaker deals with the guard. Intel goes to the sweep you cannot read.

## Map
```
##########################
#S....#..........#.......#
#.....#..........#.......#
#.....D....K.....L....T..#
#.....#..........#.......#
#X....D..........D.......#
##########################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m11_finale.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 55 ticks, 1 star(s), 18 actions
- **fastest unseen approach (3-star route)** — 56 ticks, 3 star(s), 19 actions
- **without: no upper door** — 59 ticks, 1 star(s), 23 actions
- **without: no lower door** — 55 ticks, 1 star(s), 18 actions

## Intended alternatives (`alt_bans`)
- no upper door — bans cells [[6, 3]]; intended 3-star approach; best possible stars 3
- no lower door — bans cells [[6, 5]]; intended 3-star approach; best possible stars 3

## Known failure
- walk straight to the target → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 18 actions or fewer.
- **Never Idle** (`no_waiting`): Finish without using WAIT.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
