# M5 — The Vault (`m3_vault`)

- **Chapter:** 2 — Advanced   **Difficulty:** 3 (Moderate)   **Par:** 57 ticks   **Fastest unseen:** 51 ticks
- **Learning outcome:** Combine guards, a camera, a keycard and a locked door; plan the whole operation, not just the next step.
- **One-line skill:** Combine a camera, two guards and a keycard
- **Map:** 22x7, 2 guard(s), 1 camera(s). **Equipment/intel:** intel 2 point(s)
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, suspicion_threshold=3

## Briefing
Layered security. A guard sweeps the lobby and office, a camera covers the office, and a second guard paces the vault behind a locked door. Take the vault's contents and leave through the lobby exit.

## Hint (shown only on request)
Everything at once: two guards, a camera, a key and a locked vault. Time the guard in the lobby; the camera has a long blind phase. You have 2 intelligence points for 3 unknowns: choose what to learn. A second panel sits in the key room: reach it while the camera looks at the wall.

## Map
```
######################
#S....#.....#........#
#.....D.....#........#
#.....#..K..L...T....#
#.....#.....#........#
#X....#.....#........#
######################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m3_vault.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 51 ticks, 3 star(s), 24 actions
- **without: no lobby panel** — 51 ticks, 3 star(s), 26 actions
- **without: no key-room panel** — 52 ticks, 1 star(s), 22 actions
- **without: no camera panel at all (timing only)** — 52 ticks, 1 star(s), 24 actions

## Intended alternatives (`alt_bans`)
- no lobby panel — bans cells [[5, 5]]; intended 3-star approach; best possible stars 3
- no key-room panel — bans cells [[7, 1]]; fallback approach; best possible stars 2
- no camera panel at all (timing only) — bans cells [[5, 5], [7, 1]]; fallback approach; best possible stars 1

## Known failure
- rush straight to the vault → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 22 actions or fewer.
- **Hands Off the Panel** (`no_camera_disabled`): Finish without disabling any camera.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
