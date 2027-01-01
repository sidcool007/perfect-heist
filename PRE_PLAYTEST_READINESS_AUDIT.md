# Perfect Heist — Pre-Playtest Readiness Audit

> **STATUS: HISTORICAL — NOT CURRENT.** Snapshot on branch `audit/pre-playtest-hardening` (2026-12-31, 1255 checks, seven missions). Kept as dated evidence; do not treat its scores, counts or facts as the current state. Current state: `docs/audit/baseline/`, `docs/audit/01`–`09`, `TEST_MATRIX.md`.

**Branch:** `audit/pre-playtest-hardening` (from `main` @ `fc7550c`) · **Date:** 2026-12-31 · **Engine:** Godot 4.3 (headless)
**Regression:** `./run_tests.sh` → **1255 checks, 0 failed**, exit 0, no engine script errors (script errors fail the run).

> **Honesty statement.** Everything marked *Verified* below was verified by an automated test or measurement that was actually run, and the
> evidence is named. Nothing here was verified on an Android device, by a screen reader, by colour-vision-deficient players, or by human
> playtesters. Screenshots were inspected by the author only. Where a finding was reproduced on the **old** code, the reproduction is
> stated; where it was derived from reading the old code, that is stated too.

## 1. Verdict

| Gate | Result | Basis |
|---|---|---|
| **A** Save integrity | **PASS** | 94 checks incl. exhaustive crash-point enumeration and 200 random-fault saves; 0 violations |
| **B** Solver correctness | **PASS** | Differential vs independent exhaustive BFS; 4 solver defects found *by that test* and fixed; 34 checks |
| **C** Mission/plan/draft input safety | **PASS** | Strict schema, 173 checks, 600 mutated missions / 600+ mutated plans / 480 mutated drafts, 0 crashes |
| **D** UI reliability + performance | **PASS (desk-level)** | Layout audit at 5 viewport/scale configs with negative controls; seek/audio/preview equivalence tests. *Not device-verified.* |
| **E** Mission + campaign quality | **PASS (desk)** | Star policy, teaching order, difficulty order, second stealth routes (E-05) and par slack (E-09) fixed and tested. E-06/E-08 (intel/equipment economy) need player data |
| **R** Android release | **NOT READY** | Debug-signed, v2-only, never run on a device (see `RELEASE_READINESS.md`) |

**Recommendation:** every desk-auditable gate (A–E, accessibility, guards) now passes. Human playtesting can begin **as soon as the APK has been run on real devices** (R-03),
which is the only remaining blocker — it cannot be done from this environment. See `IMPLEMENTATION_ROADMAP.md`.

## 2. What changed (by commit)

`07bb3b8` A · `1c5f3cd` B · `469f687` C · `6fe5df1` D + E + accessibility + guard audits · reports (this commit).
Simulation rules were **not** changed except two documented defect fixes: `Guard.key()` (solver state identity only; no gameplay effect) and the
shared `Simulation.throw_error()` (same rule as before, now single-sourced). All four missions' reference solutions, known failures and stored
tick counts still reproduce exactly. Par values were re-derived (E-01) — that is a content rule change, not a simulation change.

## 3. Method and independence of evidence

* **Audit first, then fix.** For B the independent reference search and a seeded mission generator were built *before* touching the solver and
  run against the old solver to obtain counterexamples (B-01..B-04). For C the old code was run on malformed input in a separate checkout.
* **Differential testing** (`tests/reference_bfs.gd`): exhaustive BFS over `(tick, full state)` that tries *every* primitive at every state and
  lets the authoritative simulation reject illegal ones. It shares no code with `src/sim/solver.gd`.
* **Negative controls.** Tests that could pass vacuously were given controls that must fail: layout audit (injected oversized / overlapping /
  tiny controls), contrast checker (known 21:1 and 4.48:1 values; the old menu colours must fail AA), fault-injection (each fault class must
  change the outcome). Several of my own tests were found vacuous or wrong this way and fixed (see T-01..T-04).
* **Determinism.** The mission generator once used Godot's *global* RNG via `Array.shuffle()`, making "seed N" irreproducible (T-01). It is
  now seeded locally; every cited seed is reproducible.

## 4. Finding index

Severity: **P0** corrupts player data / wrong central promise / crash on bad input · **P1** serious defect or rule violation · **P2** quality ·
**P3** note. Status: **Verified** (test evidence) · **Fixed, not device-verified** · **Open** · **Accepted** (documented design decision).

| ID | Sev | Area | Title | Status | Detail in |
|---|---|---|---|---|---|
| A-01 | P0 | Save | Invalid primary copied over a valid backup, return code ignored | Verified | §5 |
| A-02 | P0 | Save | Primary deleted as rename fallback → total loss on 2nd failure | Verified | §5 |
| A-03 | P0 | Save | Writes not checked or verified; torn/lying writes accepted | Verified | §5 |
| A-04 | P1 | Save | Future-version saves rewritten destructively | Verified | §5 |
| A-05 | P1 | Save | No explicit migrations; sections not independently validated | Verified | §5 |
| A-06 | P1 | Save/UI | Save failures invisible to the player | Verified | §5 |
| A-07 | P2 | Save | Every plan edit / slider tick wrote to disk | Verified | §5 |
| B-01 | P0 | Solver | Solution returned at generation → suboptimal | Verified | §6 |
| B-02 | P0 | Solver | Visited-on-generation dedup, no best-cost relaxation | Verified | §6 |
| B-03 | P0 | Solver | Noisemaker candidates incomplete → false "unsolvable" | Verified | §6 |
| B-04 | P0 | Solver | State key omitted guard detour content → merged states | Verified | §6 |
| B-05 | P1 | Solver | "Not found" conflated *exhausted* with *state-limited* | Verified | §6 |
| B-06 | P1 | Solver | Bans wrongly excluded noise targets | Verified | §6 |
| B-07 | P1 | Content | m4 par/unseen derived with the faulty solver | Verified | §6 |
| B-08 | P2 | Solver | Heuristic admissibility/consistency unproven | Verified | §6 |
| C-01 | P0 | Input | Missing/invalid mission → assertion/crash/`null` guard | Verified | §7 |
| C-02 | P0 | Input | Plan validator indexed unchecked JSON → crash | Verified | §7 |
| C-03 | P1 | Input | Draft restore trusted saved actions | Verified | §7 |
| C-04 | P1 | Input | "Plan unfinished" detected by message substring | Verified | §7 |
| C-05 | P2 | Input | Errors were unstructured strings | Verified | §7 |
| D-01…D-08, V-*, X-* | | UI | see `UI_UX_AUDIT.md` | | UI_UX |
| E-01…E-07, G-* | | Design | see `GAME_DESIGN_AUDIT.md` | | GAME_DESIGN |
| R-01…R-08 | | Release | see `RELEASE_READINESS.md` | | RELEASE |
| T-01…T-04 | P2 | Test infra | Defects in my own tests, found and fixed | Verified | §8 |

## 5. Workstream A — save integrity

Common: *File* `src/app/save_manager.gd` · *Regression tests* `tests/suites/save_suite.gd` (94 checks) · *Dependencies* none (A has no upstream).

**A-01 (P0) Invalid primary copied over a valid backup.** *Function* `save()`. *Evidence (code @ fc7550c)*: `DirAccess.copy_absolute(path, path + ".bak")`
ran unconditionally and its result was ignored. *Pre-fix failure not executed* (no fault seam existed). *Root cause* backup rotation assumed the
primary was good. *Correction* rotate only from a primary that passes full validation with zero issues, verify the copy, install atomically via
`.bak.tmp`. *Tests* `_corrupt_primary_valid_backup` ("invalid primary was NOT copied over the valid backup", quarantine to `.corrupt`),
`_independent_sections` ("partially invalid primary is not rotated into the backup"). *Acceptance* backup bytes unchanged after saving over a
corrupt primary. **Verified.**

**A-02 (P0) Primary deleted as rename fallback.** *Function* `save()` (`remove_absolute(path)` then rename again). *Evidence (code)*: if the
second rename also failed, no primary remained. *Correction* the primary is never deleted; a failed commit leaves it byte-for-byte untouched.
*Tests* `_failed_rename`, `_crash_point_enumeration` (crash after every one of 14 filesystem operations during a save: the disk always loads a
committed state), `_random_fault_property` (25 trials × 8 saves, faults of kind error/torn/corrupt on write/rename/copy/remove, plus random
crashes: 0 violations). *Acceptance* "No known failure sequence destroys the last valid save" — **Verified**.

**A-03 (P0) Writes unchecked.** *Evidence (code)*: `FileAccess.open` null returned false but `store_string`/`close` errors were ignored; nothing
read back. *Correction* error-returning filesystem seam (`src/app/fs.gd`), write to temp, **read back and compare**, only then commit.
*Tests* `_failed_write`, `_torn_write`, `_corrupt_write_detected` (a write that claims success but stores wrong bytes is caught as
`E_SAVE_VERIFY`). **Verified.**

**A-04 (P1) Future-version saves rewritten.** *Evidence (code)*: unknown versions were loaded and re-saved, dropping unknown fields.
*Correction* a version above the supported one puts the manager in a read-only `locked_future` state: no `.bak`, no `.tmp`, no rewrite.
*Tests* `_future_version` (bytes identical after load + record + save attempts; also when the future file appears between load and save, and
when only the backup is from the future). **Verified.**

**A-05 (P1) No explicit migrations / section validation.** *Correction* ordered `_migrate_step` (v1→v2 adds `drafts`), `inspect()` validates
missions, drafts and settings **independently** (bad entries dropped with `{code,path,message}` issues, good ones kept). *Tests* `_migration`,
`_independent_sections` (incl. 8 junk roots). **Verified.**

**A-06 (P1) Save failures invisible.** *Correction* persistent red banner with **Retry save** (not a toast; survives navigation and toast
timeouts; no retry for future-version locks); status line "Progress saved / Saving… / Progress not saved". *Tests* `_ui_banner_and_debounce`,
layout audit "plan+banner+toast" at all 5 configs. **Verified** (headless UI; not on device).

**A-07 (P2) Disk write per UI event.** *Evidence (code)*: `_store_settings` and `_refresh_plan` called `save()` directly. *Correction* 0.7 s
debounce; results, back, pause and Retry flush immediately. *Test* 30 plan edits + 30 slider events → **0 filesystem operations** until the
flush, then one save of ≤10 operations. **Verified.**

## 6. Workstream B — solver correctness

Common: *Files* `src/sim/solver.gd`, `src/sim/guard.gd` (`key()`), `src/sim/simulation.gd` (`throw_error`) · *Tests*
`tests/suites/solver_suite.gd` (34 checks), `tests/reference_bfs.gd`, `tests/mission_gen.gd`, `tools/diff_solver.gd`.

**Baseline evidence (old solver, fc7550c, deterministic generator, reproducible):**
seeds 1–60 → 43 agree, **14 mismatch**, 3 skipped (reference capped). All 14 are noisemaker missions. Of the 12 inspected individually, 8 returned a longer-than-optimal solution
(seed 5: optimum 7, solver 13; seed 8: 6 vs 14; seed 32: 10 vs 20; seeds 17, 18, 36, 38, 45) and 4 reported "unsolvable, exhausted" for
solvable missions (seeds 19, 24, 26, 42). Noise-free seeds 61–399 → 119 compared, **1 mismatch: seed 360, optimum 12, old solver 13.**

**B-01 (P0) Goal returned at generation.** *Function* `solve()`. *Root cause* the first generated successful child was returned; a cheaper goal
could still sit in the queue. *Correction* goals are queued with `f = g` and returned only when popped. *Test* `_pinned_regressions` (seed 360: 12,
with replay). **Verified.**

**B-02 (P0) No best-cost relaxation.** *Root cause* states were marked visited when *generated*; a later cheaper path was discarded.
*Correction* per-state best `g`, cheaper paths replace entries, stale queue entries skipped on pop. *Tests* `_relaxation_cases` (8 pinned seeds
found by search that provably exercise relaxation/stale skipping, 32 of ~700 seeds do; each equals the reference). **Verified.**

**B-03 (P0) Incomplete noisemaker candidates.** *Root cause* throws were generated only at designer-declared `noise_spots`; without them a
solvable mission was reported *exhausted*. *Correction* candidates at **every** cell the simulation accepts, validated by the shared
`Simulation.throw_error()`. *Tests* `_noisemaker_candidates` (candidate set == brute-force set of legal cells; each accepted by `step()`),
regression seeds 5, 8, 19, 24. **Verified.**

**B-04 (P0) State key omitted detour content.** *Found by the differential test after B-01..B-03 were fixed* (seed 54: optimum 8, solver 10).
*Root cause* `Guard.key()` recorded position and detour step index but not where the detour was heading; two different noisemaker throws could
yield "equal" states. *Correction* include `detour.hash()`. *Test* differential + `_differential` sample. **Verified.**

**B-05 (P1)** result now has `status` ∈ `solved | exhausted | limit`; *unsolvability is claimed only for `exhausted`*. *Tests*
`_status_semantics` (state-limit → `limit`; both-doors-banned → `exhausted`; 1-wide corridor blocked by a stationary guard → `exhausted`, reference
agrees); mission tests now require `exhausted` for every expected-unsolvable case. **Verified.**

**B-06 (P1)** throws were skipped at banned cells; bans restrict where the *player walks*. *Test* `_noisemaker_candidates`. **Verified.**
**B-07 (P1)** m4's stored `unseen_fastest` was 43; the true value is 42. Re-derived; see E-01. **Verified.**
**B-08 (P2)** `heuristic` documented admissible + consistent; *tests* `_heuristic_properties`: consistent on every explored transition
(h(s) ≤ 1 + h(s'), goal transitions h ≤ 1) and admissible against the independent reference's true cost-to-go on sampled mid-search states. **Verified.**

**Acceptance evidence.** In-suite differential: A* and reference agree on solvability and optimal ticks on all compared generated missions plus
banned-cell and unseen-only variants; every solver result replays through `Simulation` with identical ticks and also executes as a structured
plan. Large run (`tools/diff_solver.gd -- 100 150`, seeds 100–249): **145 compared, 0 mismatches** (solvability, optimal ticks, and `status=exhausted` for
unsolvable ones); 5 seeds skipped because the reference hit its own state cap.

## 7. Workstream C — input safety

Common: *Files* `src/sim/mission_schema.gd` (new), `mission.gd`, `map_grid.gd`, `guard.gd`, `camera.gd`, `plan.gd`, `plan_validator.gd`,
`src/app/planner.gd` · *Tests* `tests/suites/schema_suite.gd` (173 checks).

**C-01 (P0) Mission loading crashed on bad data.** *Evidence (reproduced on fc7550c)*: missing file → `Assertion failed: cannot open …`; a guard
patrol crossing a wall → `Assertion failed: guard g patrol waypoints not connected` and a **`null` guard in `make_guards()`**; a camera with
`"facings": []` → `Invalid access of index '0'`. (In a release export `assert` is stripped, so the `null` guard would crash later.)
*Correction* `MissionSchema.validate()` runs **before any object exists** and returns `[{code,path,message}]`; `Mission.parse/load_file` return `null`
+ `last_errors`, never assert; unknown fields rejected; connectivity/reachability/ids/intel/equipment/rules all checked. *Tests* 44 targeted
rejection cases + 5 non-object roots (each asserts the code and that no `Mission` is constructed), 600-mutation fuzz (accepted mutants are also built, simulated and
searched), garbage documents, `load_file` of missing/invalid/array files, UI shows "mission unavailable" instead of crashing. **Verified.**

**C-02 (P0) Plan validator crashed on malformed JSON.** *Evidence (reproduced on fc7550c)*: 9 junk plans → **5 script errors**
(`size()` on `Nil`/`String`, `String == int`, assigning `int`/`Nil` to a `Dictionary`). *Correction* total validator (`validate_detailed`) using
`MissionSchema.as_int/as_cell`; `Plan.cell_of` safe. *Tests* 30+ junk-plan shapes (wrong types, missing fields, huge numbers, bools, dicts), plan fuzz (mutated reference solutions: still-valid mutants are
executed), planner never stores a malformed action. **Verified.**

**C-03 (P1) Draft restore trusted saved data.** *Correction* `draft_errors()` checks shape before indexing and validates every step against the
*current* mission rules; stale drafts rejected. *Tests* 20 handcrafted bad drafts, 480-draft fuzz (anything restored is legal). **Verified.**
**C-04 (P1)** "plan unfinished" was `err.contains("no termination")`; now by code (`UNFINISHED`). **Verified.**
**C-05 (P2)** every error carries `E_*` code, field path (e.g. `guards[0].patrol[1]`), player-readable message. **Verified.**

## 8. Defects in my own test infrastructure (found by negative controls)

| ID | Defect | Fix |
|---|---|---|
| T-01 | Generator used global-RNG `Array.shuffle()`; seeds irreproducible, a differential mismatch could not be reproduced | local seeded Fisher-Yates |
| T-02 | A script error inside an async test could hide behind a green summary | `run_tests.sh` fails on any `SCRIPT ERROR`/`Parse Error`; completion flags |
| T-03 | `tools/run_suite.gd` hung instead of failing when a suite failed to parse | exits 2 |
| T-04 | Several assertions were vacuous (`… or true`, conditional-on-precondition, arbitrary thresholds) | replaced by real checks; arbitrary thresholds now justified |

## 9. Not covered by this audit (explicit)

Device performance, battery, thermal, real touch accuracy, TalkBack/screen reader, colour-vision simulation, Play-Store packaging, store policies,
privacy review of any future telemetry, localisation, and every human-factors question (enjoyment, comprehension, retry motivation). The
contingency experiment (GDD §11/M4) was not built; it requires players.
