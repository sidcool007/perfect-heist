# 02 Solver correctness
**Status: PASS (automated).** `run_suite -- solver` → **34 passed, 0 failed** (96 s).
- Best-cost search (A*) with a state key of (tick mod patrol/camera period, player cell, key, target progress, noise left, intel-visible state); documented in `src/sim/solver.gd`.
- Independent oracle: `tests/reference_bfs.gd` (shares no solver code) — optimal ticks and solvability agree on all generated missions (plain, banned-cell and unseen variants). `tools/diff_solver.gd -- 100 150` → 145 compared, **0 mismatches** (run before this branch; solver code unchanged since).
- Heuristic admissible and consistent (tested); noisemaker candidates complete and validated; status semantics `solved | exhausted | limit` (a limit is never reported as "unsolvable"); pinned counter-examples to the original solver.
- New missions were produced with this solver and are re-verified by `content_suite` (356 checks).
