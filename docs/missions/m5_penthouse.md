# M8 — The Penthouse (`m5_penthouse`)

- **Chapter:** 2 — Advanced   **Difficulty:** 4 (Hard)   **Par:** 61 ticks   **Fastest unseen:** 49 ticks
- **Learning outcome:** The noisemaker as a necessity: one guard sweeps the key row, so only a well-placed distraction opens the window. Plan the whole job and spend intel where it matters.
- **One-line skill:** Two guards: the noisemaker opens the only window
- **Map:** 22x7, 2 guard(s), 0 camera(s). **Equipment/intel:** noisemaker x1, intel 1 point(s)
- **Rules:** acquire_ticks=2, close_range=2, max_ticks=150, noise_radius=8, suspicion_threshold=3, throw_range=6

## Briefing
The penthouse safe is sealed behind a locked door. A guard walks the lobby and another sweeps the hall where the keycard lies. You have one noisemaker and a little intel. Use them where they buy a real window.

## Hint (shown only on request)
The hall guard sweeps the key row and cannot be timed around: spend your one intel point on him, then throw the noisemaker so his detour opens a window for the key and the locked door.

## Map
```
######################
#S.....#.......#.....#
#......D...K...#.....#
#......#.......#..T..#
#......#.......L.....#
#X.....D.......#.....#
######################
```
S start, X exit, T target, K keycard, D door, L locked door, # wall. Guards/cameras are listed in `missions/m5_penthouse.json`.

## Strategies (each replayed by the test-suite through the authoritative simulation)
- **fastest approach** — 46 ticks, 1 star(s), 16 actions
- **fastest unseen approach (3-star route)** — 49 ticks, 3 star(s), 20 actions
- **without: no noisemaker** — 50 ticks, 1 star(s), 20 actions
- **without: no lower lobby door** — 49 ticks, 1 star(s), 20 actions

## Intended alternatives (`alt_bans`)
- no noisemaker — bans cells []; fallback approach; best possible stars 1
- no lower lobby door — bans cells [[7, 5]]; intended 3-star approach; best possible stars 3

## Known failure
- walk straight to the safe → `detected`

## Optional challenges (never affect stars or unlocking)
- **Minimalist** (`max_actions`): Finish with 16 actions or fewer.
- **No Distractions** (`no_noisemaker`): Finish without throwing the noisemaker.

Validation: solver-derived par/stars, differential BFS oracle and challenge achievability are enforced by `tests/suites/content_suite.gd`.
