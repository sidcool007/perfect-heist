# Baseline c73351c (2027-01-01T15:30:21.564140Z)

Status **PASS** — full run: 1671 passed, 0 failed (including standalone-suite re-runs), 0 engine error lines, core exit 0.

Commit `c73351c290ac760781a05dfc10ab6bc69dd3c4c6`, branch `phase0/baseline-ci-sdk`, dirty files 7, version/name="0.11.0", 4.3.stable.official.77dcf97d8.

| Suite | Passed | Failed | Seconds |
|---|---|---|---|
| core (`tests/run_tests.gd`) | 1671 | 0 | 401 |
| save | 102 | 0 | 1 |
| solver | 34 | 0 | 103 |
| schema | 198 | 0 | 32 |
| ui | 70 | 0 | 14 |
| board | 34 | 0 | 0 |
| content | 356 | 0 | 188 |
| accessibility | 16 | 0 | 1 |
| guard | 21 | 0 | 1 |
| audio | 36 | 0 | 3 |
| tutorial | 17 | 0 | 1 |
| player_experience | 112 | 0 | 2 |
| design | 47 | 0 | 1 |

Reconciliation: full run total 1671 = standalone suites 1043 + core-own 628 (core-own is derived by subtraction, not independently counted).

Skipped / inconclusive: not tracked: the harness has only pass/fail (no skip or inconclusive result type yet; see plan 5.3)

Raw output: `tests_core_raw.txt`, `tests_suites_raw.txt`.

Note: the run executed on `c73351c` plus uncommitted Phase 0 tooling only (baseline/CI/SDK scripts, README paragraph); no game source or test file was modified. Core wall time 401 s was measured by the original run; this report was rebuilt from its raw files.
