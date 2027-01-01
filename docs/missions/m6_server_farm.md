# M10 — The Server Farm (`m6_server_farm`)

- **Chapter:** 3 — Master Heists   **Difficulty:** 5 (Very hard)   **Par:** 74 ticks   **Fastest unseen:** 67 ticks
- **Learning outcome:** The finale: several watchers at once. Decide which camera to disable and which to time, while two guards keep their own rhythm.
- **One-line skill:** Juggle two cameras and two guards
- **Map:** 24x7, 2 guard(s), 2 camera(s). **Equipment/intel:** none
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, suspicion_threshold=3

## Briefing
The data vault is sealed behind a locked door and two ceiling cameras cover the server hall. A guard patrols each side. Get the keycard, take the files and leave unseen.

## Hint (shown only on request)
Two cameras sweep the hall: shut one down at its panel and time the other, or use the blind phases. The keycard is in the hall.

## Map
```
########################
#S.....#........#......#
#......D........L...T..#
#......#...K....#......#
#......#........#......#
#X.....D........#......#
########################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m6_server_farm.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 58 ticks, 1 star(s), 21 actions
- **fastest unseen approach (3-star route)** — 67 ticks, 3 star(s), 26 actions
- **without: no upper door** — 59 ticks, 1 star(s), 24 actions
- **without: no lower door** — 58 ticks, 1 star(s), 21 actions
- **without: no lobby panel (c1)** — 59 ticks, 1 star(s), 26 actions

## Intended alternatives (`alt_bans`)
- no upper door — bans cells [[7, 2]]; intended 3-star approach; best possible stars 3
- no lower door — bans cells [[7, 5]]; intended 3-star approach; best possible stars 3
- no lobby panel (c1) — bans cells [[3, 3]]; fallback approach; best possible stars 1

## Known failure
- rush straight to the vault → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 21 actions or fewer.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
