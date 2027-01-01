# M1 — The Gallery (`m1_gallery`)

- **Chapter:** 1 — Training   **Difficulty:** 1 (Easy)   **Par:** 47 ticks   **Fastest unseen:** 36 ticks
- **Learning outcome:** Guards see in a cone, walls block sight, and timing matters.
- **One-line skill:** Read a guard's patrol and time your moves
- **Map:** 16x9, 1 guard(s), 0 camera(s). **Equipment/intel:** none
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, suspicion_threshold=3

## Briefing
Steal the exhibit from the east hall and leave through the service door where you came in. One guard patrols the east hall; walls block his sight.

## Hint (shown only on request)
Drag the tick slider to watch the guard's patrol. Stay out of his yellow cone; walls block his sight. Two doors lead to the east hall.

## Map
```
################
#S.............#
#......#.......#
#..##..#...T...#
#..##..........#
#..##..#.......#
#......#.......#
#X.....#.......#
################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m1_gallery.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 36 ticks, 3 star(s), 16 actions
- **without: no central door** — 42 ticks, 3 star(s), 16 actions

## Intended alternatives (`alt_bans`)
- no central door — bans cells [[7, 4]]; intended 3-star approach; best possible stars 3
- no north door — bans cells [[7, 1]]; intended 3-star approach; best possible stars 3
- both doors banned (sanity) — bans cells [[7, 1], [7, 4]]; intended 3-star approach; best possible stars n/a (expected unsolvable)

## Known failure
- naive shortest path → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 16 actions or fewer.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
