# 02 Solver correctness
**Status: PASS (automated).** `run_suite -- solver` → **34 passed, 0 failed** (96 s).
- Best-cost search (A*) with a state key of (tick mod patrol/camera period, player cell, key, target progress, noise left, intel-visible state); documented in `src/sim/solver.gd`.
- Independent oracle: `tests/reference_bfs.gd` (shares no solver code) — optimal ticks and solvability agree on all generated missions (plain, banned-cell and unseen variants). `tools/diff_solver.gd -- 100 150` → 145 compared, **0 mismatches** (run before this branch; solver code unchanged since).
- Heuristic admissible and consistent (tested); noisemaker candidates complete and validated; status semantics `solved | exhausted | limit` (a limit is never reported as "unsolvable"); pinned counter-examples to the original solver.
- New missions were produced with this solver and are re-verified by `content_suite` (356 checks).

## Phase 2 additions (this branch)
- `docs/SIM_TICK_CONTRACT.md`: canonical tick order, simultaneous-event tie-breaks, state-key inventory, result semantics.
- `simkey_suite` (21) and `tickorder_suite` (9): see TEST_MATRIX. Negative controls show the key tests can fail.
- **Finding (CONFIRMED, fixed in the harness):** the solver differential test silently skipped cases whose reference search hit its cap (`continue`). They are now reported as **INCONCLUSIVE** by a new runner result type: current full run has 2 (`gen_7` plain, `gen_22` banned-cell variant). They are not passes; they are visible in `summary.json`. Remaining work under plan 5.3: raise or shard the reference cap so these become decided, and run ≥ 100 seeds in CI.
