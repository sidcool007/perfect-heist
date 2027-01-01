# Perfect Heist — Implementation Roadmap (dependency order)

> **STATUS: HISTORICAL — NOT CURRENT.** Early dependency-ordered roadmap written for the 0.9.0 build. Kept as dated evidence; do not treat its scores, counts or facts as the current state. Current state: the master execution plan (`docs/MASTER_PLAN.md`).

Status key: ✅ done & test-verified · 🟡 partial · ⬜ open. "Verified" means an automated test or measurement was run (see `TEST_MATRIX.md`).

## Done on this branch (`audit/pre-playtest-hardening`)

| Order | Item | Status | Evidence |
|---|---|---|---|
| 1 | **A** Save integrity (A-01…A-07) | ✅ | save_suite 94 |
| 2 | **B** Solver correctness (B-01…B-08) | ✅ | solver_suite 34 + 145-mission differential, 0 mismatches |
| 3 | **C** Input safety (C-01…C-05) | ✅ | schema_suite 174 |
| 4 | **D** UI reliability/perf (D-01…D-10) incl. board zoom/pan | ✅ (desk) | ui_suite 35, board_suite 21 |
| 5 | **E** star policy, references, learning outcome, teaching order, difficulty order, second stealth routes, par slack (E-01…E-05, E-07, E-09) | ✅ | content_suite 140 |
| 6 | Accessibility desk audit (X-01…X-04) | ✅ | accessibility_suite 16 |
| 7 | Guard edge cases (G-01…G-07) | ✅ (pinned) | guard_suite 21 |

## Remaining — in dependency order

| Order | Item | Why this order | Depends on | Acceptance | Status |
|---|---|---|---|---|---|
| R1 | **E-03** split m2 (new m1b The Archive; intel moved to m3) | teaching order | none | ≤ 2 new mechanics/mission — `content_suite` | ✅ |
| R2 | **E-05** second stealth approach for m2/m3 (second camera panel in the key room) | star equity | R1 ✅ | every intended approach reaches 3★; caps derived — `content_suite` | ✅ |
| R3 | **E-04** reorder ✅ · **E-09** par slack = max(4, 10 %) ✅ | needs final mission set | R1, R2 | effort monotone; slack rule — `content_suite` | ✅ |
| R4 | **R-03** install the APK on ≥ 3 real devices (low/mid/high, 16:9 and 20:9); record frame time, touch feel, safe-area, back/pause/resume | the largest unknown | none | `RELEASE_READINESS.md` checklist rows ticked with device names | ⬜ |
| R5 | **X-05** buttons raised to 80 px ✅; **confirm real mm on devices** ⬜ | needs R4 | R4 | touch targets ≥ 7.6 mm (48 dp) measured | 🟡 |
| R6 | **V-02** actor gliding + detection ring + reduce-motion ✅ (**feel on device** ⬜); path preview before a move ⬜ | comprehension of failure | R4 | tested; feel to confirm | 🟡 |
| R7 | **R-01/R-02** real release signing (v1–v3) with a **user-owned** keystore; AAB; target-API check | store requirements | official Android build-tools (host `dl.google.com` must be allowed) | `apksigner verify` v1–v3 true; installs on API 21+ | ⬜ |
| R8 | **G-05** alert propagation / hearing (GDD §8.5) — *deliberately deferred: changes every solution space; decide with playtest data* | feature, not a defect | R3 ✅ | design + tests + solver support (state key!) | ⬜ |
| R9 | **E-06 / E-08** economy tuning of intel and equipment | *requires playtest data* | human playtests | decision recorded in SSOT | ⬜ |
| R10 | Contingency experiment (GDD M4) | needs players | R4 + R9 | A/B result | ⬜ |
| — | **Gate to start human playtesting** | all desk-auditable gates | **R4 only remains** (R1, R2 ✅) | APK run on real devices without a crash | ⬜ |

## Rules for the next change-set
1. Any change to `Simulation`, `Guard` or `Camera` **must** also update `Guard.key()` / `state_key()` and re-run the solver differential (`tools/diff_solver.gd`).
2. Any change to a mission file **must** re-run `tools/analyze.gd <id> --write-par --write-refs` and pass `content_suite`.
3. New UI controls **must** appear in the layout audit's screens; new events that make sounds **must** appear as text.
4. Never claim "unsolvable" unless the solver says `exhausted`.
