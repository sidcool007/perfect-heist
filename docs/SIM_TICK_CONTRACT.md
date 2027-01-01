# Simulation tick contract and solver state key

> **Last verified against commit `2657496`.** Behaviour is owned by `src/sim/simulation.gd`; this page is the canonical description. Every rule below is pinned by a test named in the right-hand column.

## 1. One tick, in order (`Simulation.step`)
| # | Step | Deterministic tie-break | Pinned by |
|---|---|---|---|
| 1 | Resolve the player's primitive (move, wait, acquire, pickup, disable, throw, exit request). DISABLE and THROW take effect here. | one primitive per tick | `tickorder_suite` (disable before perception) |
| 2 | Advance every guard along its patrol/detour (index order), then rotate every camera (index order). | array index | `guard_suite`, `tickorder_suite` |
| 3 | Contact check: player on a guard's cell, or a swap. The player has already moved, so the player moves first. | — | `tickorder_suite` (swap = contact) |
| 4 | Perception + suspicion for guards (index order), then enabled cameras (index order), using post-move positions. Seen +1 (+2 within `close_range`), unseen −1 to floor 0; reaching `suspicion_threshold` = detected. | first watcher to reach the threshold is the reported cause; every detection is logged in index order | `tickorder_suite` (two guards), `run_tests` |
| 5 | Objective updates (acquire progress). | — | `run_tests` |
| 6 | Record the trace snapshot and events. | events appended in the order they occur above | `tickorder_suite` (identical event log on repeat runs) |
| 7 | Terminal check: detection/contact fails the mission **even on an exit tick**; otherwise a requested exit with the target succeeds; `max_ticks` ends in `timeout`. Then `tick += 1`. | failure beats success | `tickorder_suite` (detection beats exit) |

Forbidden in `src/sim/`: randomness, wall-clock time, `Dictionary` iteration for game state, frame timing. Enforced by a source scan in `tickorder_suite` and by repeat-run equality.

## 2. Solver state key (`Simulation.state_key`)
The solver merges two states that have the same key and keeps the cheaper path, so the key must contain everything that can change the future. Every script variable of `Simulation`, `Guard` and `Camera` is classified in `tests/suites/simkey_suite.gd` (adding an unclassified variable fails the suite).

| Class | Meaning | Fields |
|---|---|---|
| KEY | in the key | player cell, has_key, target_acquired, acquire_progress, noise_left; per guard: idx, and (only while disturbed: suspicion > 0, seeing, or on a detour) pos, suspicion, sees_player, last_seen, detour content hash, detour_i; per camera: phase mod period, suspicion, disabled |
| DERIVED | function of KEY fields | guard facing, camera facing, camera sees_player (affects only events/rating, proven not to alter outcomes by the sufficiency test) |
| CONST | fixed by the mission | ids, patrol cells, facings, hold, ranges, panels, mission, record flag |
| HORIZON | `tick` | only matters against `max_ticks`; A* keeps the smaller-g path per key, which is dominant for the budget |
| RATING | `ever_sighted` | changes stars only; the solver's `unseen` mode prunes sighted states instead of keying on it |
| OUTPUT | done, outcome, cause, events, trace | terminal/recording data; finished states are never expanded |

Tests (`simkey_suite`, 21): inventory; one-field-at-a-time paired states (each KEY field changes the key; excluded fields do not); and a sufficiency property test — 16,000+ same-key pairs reached by different random histories (8 missions, fixed seeds) must have identical futures under identical continuations. Negative controls performed: removing `camera.suspicion` from the key is caught by both the paired test and the sufficiency test (3 mismatches); removing `acquire_progress` is caught by the paired test only (random walks rarely reach the target, so sufficiency alone would miss it — a known limit of that test).

## 3. Solver result semantics
`Solver.solve` returns `status`: `solved` (optimal), `exhausted` (whole reachable space searched: proven unsolvable under the bans), `limit` (stopped at the state cap: **unknown**, never treated as unsolvable). Test outcomes are PASS, FAIL or INCONCLUSIVE; an undecidable differential case (reference search capped) is reported with `t.inconclusive(...)` and totalled by the runners and `tools/baseline.sh`.
