# M2 — The Archive (`m1b_archive`)

- **Chapter:** 1 — Training   **Difficulty:** 2 (Moderate)   **Par:** 46 ticks   **Fastest unseen:** 39 ticks
- **Learning outcome:** Locked doors and keycards: fetch the key first, then open the way, while a guard patrols the lobby.
- **One-line skill:** Fetch a keycard to open a locked door
- **Map:** 18x6, 1 guard(s), 0 camera(s). **Equipment/intel:** none
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, suspicion_threshold=3

## Briefing
The archive room is behind a locked door. The keycard is in the records office next door. One guard walks the lobby.

## Hint (shown only on request)
Fetch the keycard (KEY) from the records office, then open the red locked door (L). Two doors connect the lobby and the office; use whichever suits the guard's timing.

## Map
```
##################
#S.....#K....#...#
#......D.....L.T.#
#......#.....#...#
#X.....D.....#...#
##################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m1b_archive.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 39 ticks, 1 star(s), 15 actions
- **fastest unseen approach (3-star route)** — 39 ticks, 3 star(s), 17 actions
- **without: no upper lobby door** — 41 ticks, 3 star(s), 13 actions

## Intended alternatives (`alt_bans`)
- no upper lobby door — bans cells [[7, 2]]; intended 3-star approach; best possible stars 3
- no lower lobby door — bans cells [[7, 4]]; intended 3-star approach; best possible stars 3

## Known failure
- walk straight through the lobby → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 13 actions or fewer.
- **Never Idle** (`no_waiting`): Finish without using WAIT.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
