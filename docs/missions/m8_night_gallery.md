# M6 — Night Gallery (`m8_night_gallery`)

- **Chapter:** 2 — Advanced   **Difficulty:** 3 (Moderate)   **Par:** 86 ticks   **Fastest unseen:** 78 ticks
- **Learning outcome:** Several patrols at once: read each rhythm on the timeline and find the moment their gaps overlap.
- **One-line skill:** Three guards, three rhythms
- **Map:** 30x7, 3 guard(s), 0 camera(s). **Equipment/intel:** intel 2 point(s)
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, suspicion_threshold=3

## Briefing
Three guards keep three different rhythms through a long gallery. The keycard is in the middle hall and the canvas is behind the locked door.

## Hint (shown only on request)
Study each guard's loop with the timeline. Their gaps line up only briefly, so plan the waits as carefully as the moves.

## Map
```
##############################
#S.....#.........#...........#
#......D.........D...........#
#......#....K....L.......T...#
#......#.........#...........#
#X.....D.........D...........#
##############################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m8_night_gallery.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 63 ticks, 1 star(s), 20 actions
- **fastest unseen approach (3-star route)** — 78 ticks, 3 star(s), 25 actions
- **without: no upper door** — 64 ticks, 1 star(s), 14 actions

## Intended alternatives (`alt_bans`)
- no upper door — bans cells [[7, 2]]; intended 3-star approach; best possible stars 3
- no upper right door — bans cells [[17, 2]]; intended 3-star approach; best possible stars 3

## Known failure
- walk straight to the target → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 14 actions or fewer.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
