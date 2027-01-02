# Perfect Heist — Test Matrix

> **Last verified against commit `2657496` (0.11.0).** Volatile facts here are owned by source or by the document named in `docs/SOURCE_OF_TRUTH.md`.

**Run everything:** `GODOT=/path/to/godot-4.3 ./run_tests.sh` (≈ 3–4 min; the solver suite's exhaustive reference searches dominate).
**One suite:** `godot --headless --path . -s res://tools/run_suite.gd -- <save|solver|schema|ui|content|accessibility|guard|board|audio|tutorial|player_experience|design>`.
`run_tests.sh` exits non-zero if **any check fails or the engine prints any `SCRIPT ERROR` / `Parse Error` / `Compile Error` / `ERROR:` line** (a script
error inside a test coroutine would otherwise hide behind a green summary). Latest full run (Phase 2 branch): **1819 checks, 0 failed, 1 inconclusive, exit 0** (1671 baseline + simkey 21 + tickorder 17 + 4 solver adversarial + savematrix 51 + campaign 15 + exploit 22 + cvd 3 + l10n 15 = 1819; suites: save 102, solver 34, schema 198, ui 70, board 34, content 356, accessibility 16, guard 21, audio 36, tutorial 17, player_experience 112, design 47, core 628).

## Suites

| Suite (file) | Workstream | Checks | Time | What it proves | Independent oracle / negative control |
|---|---|---|---|---|---|
| `tests/run_tests.gd` (legacy: pathfinding, vision, guards, detection, validator, determinism, cameras/doors/keys, noisemaker, intel, stars, planner/UI smoke, mobile behaviour) | core | 357 | ~1 min | simulation rules, deterministic replay, mission references, planner, UI flows, lifecycle | reference solutions replayed through the authoritative simulation |
| `tests/suites/save_suite.gd` | **A** | 99 | <1 s | atomic verified saves; never copy invalid→backup; never delete the primary; future-version lock (byte-for-byte); migrations; per-section validation; banner/retry; debounce | `FaultyFS` injects error/torn/corrupt/crash on any op; **exhaustive crash after each of 14 fs ops**; 25 trials × 8 saves of random faults |
| `tests/suites/solver_suite.gd` | **B** | 38 (+1 inconclusive) | ~90 s | A* == exhaustive BFS on optimal ticks/solvability (plain, banned-cell, unseen variants); replay through simulation; heuristic admissible+consistent; complete & validated noisemaker candidates; status semantics; pinned counter-examples to the old solver | `tests/reference_bfs.gd` shares no solver logic; 8 pinned seeds exercise relaxation; seeds 360/5/8/19/24 are old-solver failures |
| `tests/suites/schema_suite.gd` | **C** | 183 | ~7 s | strict schema (44 targeted cases + roots), `load_file` failures, 30+ junk plan shapes, 20 junk drafts, **750 mutated missions / 600+ mutated plans / 600 mutated drafts (150 / 120 per mission)**, UI survives a missing mission | accepted mutants are also built, simulated and searched; every error has code+path+message |
| `tests/suites/ui_suite.gd` | **D** | 70 | ~14 s | layout audit (≈ 400 portrait states × 6 window configs: clipping, overlap, touch ≥ 48 px, text fit, no horizontal overflow); modal and back-chain behaviour; cached preview == uncached == authoritative sim; replay seek/audio sync (300 random seeks); briefing shows the learning outcome | **3 injected defects must be reported** |
| `tests/suites/board_suite.gd` | **D** | 34 | ~1 s | zoom/pan geometry, anchor stability, clamping, tap vs drag vs wobble, wheel, pinch in/out, no-tap-after-pinch, zoomed tap → exact planner cell | synthetic `InputEvent*` objects |
| `tests/suites/content_suite.gd` | **E** | 356 | ~190 s | per mission: references reproduce & document their stars; ≥1 reference earns 3★; no duplicates; known failures reproduce their cause; approaches legal & avoid banned cells; `max_stars` and par policy equal solver-derived values; difficulty non-decreasing; **≤ 2 new mechanics per mission; median solver effort non-decreasing per chapter; 12 missions in 3 contiguous chapters; every challenge achievable by a reference**; campaign gate | data-driven: new missions are covered automatically |
| `tests/suites/accessibility_suite.gd` | **X** | 16 | <1 s | measured WCAG contrast for 25 pairs; colour-independence properties of the drawing code; audio independence; text-scale range | contrast function checked against 21:1 and 4.48:1; old menu colours must fail AA |
| `tests/suites/audio_suite.gd` | **X** | 36 | ~3 s | synth determinism, music = whole bars with silent seam, audible every bar, never clips, every event maps to an existing sound | (sound quality itself is not tested) |
| `tests/suites/player_experience_suite.gd` | **D** | 73 | ~3 s | plain-language debrief for every known failure, opt-in tiered hints, live projection == EXECUTE on every mission, chip/marker visible, fail sting not cut off | jargon regex set |
| `tests/suites/design_suite.gd` | **D** | 47 | ~1 s | fonts load, every icon/sprite has pixels, theme variations, route = continuous walk on every mission, menu/chapter/mission navigation and locks, debrief content, press feedback honours Reduce motion | — |
| `tests/suites/tutorial_suite.gd` | **D** | 17 | <1 s | pure step function + integration (persists through toasts, completes on EXECUTE, replay via Settings, other missions un-coached) | — |
| `tests/suites/guard_suite.gd` | **G** | 21 | <1 s | repeated detection, multiple guards, overlapping distractions, noise vs lost sight, patrol recovery, unreachable targets, shared tiles; **random-play invariant fuzz** (1,418 ticks, 250 detour ticks, 0 violations) and determinism | two identical random runs must produce identical traces |

| `tests/suites/simkey_suite.gd` | **P2** | 21 | ~25 s | every variable of Simulation/Guard/Camera classified; paired-state key tests; **16,000+ same-key pairs from different histories have identical futures** | negative controls: dropping `camera.suspicion` / `acquire_progress` from the key is detected |
| `tests/suites/tickorder_suite.gd` | **P2** | 17 | ~20 s | detection beats exit; player moves before guards; guard index order; DISABLE before perception; identical event logs; no randomness/clock/dict-order in `src/sim`; replay prefix property for every reference of every mission; exact perception boundary, suspicion escalation/decay, noise investigation + patrol resumption, guard+camera same-tick, empty patrol/camera rejected | source scan + repeat-run equality |
| `tests/suites/savematrix_suite.gd` | **P3** | 51 | <1 s | named recovery/migration scenarios M01–M12, C01–C08, H01–H02, F01, S01–S03, T01, R01 (see `docs/audit/01_save_integrity.md`): each loads safely, re-saves to a clean file, keeps the last good copy | quarantine removal is detected (M12, R01 fail) |
| `tests/suites/campaign_suite.gd` | **P4** | 15 | <1 s | registry == files == design records; every mission passes schema with unique id == file name; play-through unlocks every mission in order with no dead end; replays never lower progress; copy length limits; missing/invalid/duplicate/malformed mission rejected with coded errors | — |
| `tests/suites/exploit_suite.gd` | **P5** | 22 | ~3 s | EX-01…EX-18 of `docs/audit/EXPLOIT_MATRIX.md`: equipment limits, door/key/wall/exit legality (validator and simulation), undo/redo/remove/draft, duplicates, challenge integrity, rating determinism, validator⇒simulation agreement over 100+ random plans | — |
| `tests/suites/cvd_suite.gd` | **P7** | 3 | <1 s | protan/deutan/tritan simulation (Machado 2009) of the six semantic colours; pairs under dE 18 are listed and each must have a documented shape/label cue. Found 4 close pairs (guard~exit and target~warn under deutan; player~camera and player~exit under tritan), all with cues. A computation, **not** a test with colour-blind people | sanity check: red/green collapse under deutan |
| `tests/suites/l10n_suite.gd` | **P12** | 15 | ~20 s | catalog integrity, key resolution, no dead keys, no missing key on any screen, plurals/placeholders, pseudo-locale format safety, **pseudo-locale +35 % layout audit (≈ 30 states × 2 portrait sizes)**, untranslated-literal ratchet | +200 % text must make the audit report problems |
## Tools (evidence generators, not part of the regression run)
`tools/player_bots.gd` (simulated players), `tools/try_mission.gd`, `tools/diff_solver.gd -- <first> <count>` (large differential run; last: seeds 100–249 → 145 compared, **0 mismatches**), `tools/analyze.gd <mission>
[--write-par] [--write-refs]`, `tools/mission_report.gd`, `tools/mobile_shot.gd` (screenshots), `tools/make_icon.gd`, `tools/android/*`.

## Coverage by risk (what each defect class is protected by)

| Risk | Protected by |
|---|---|
| Lose progress on a failed/interrupted write | save_suite: crash-point enumeration + random faults |
| Corrupt/old/future save | save_suite: corrupt primary, backup, future, migration, partial sections |
| Wrong "optimal"/"unsolvable" claim | solver_suite differential + status semantics; mission tests require `exhausted` for expected-unsolvable |
| Crash on bad mission/plan/draft | schema_suite targeted + generated malformed input |
| Content that drifts (par, stars, references) | content_suite (derived from the solver, not asserted by hand) |
| UI clipped / overlapping / unreachable | ui_suite layout audit (+ negative controls) |
| Imprecise taps | board_suite |
| Replay audio out of sync | ui_suite seek tests |
| Low contrast / colour-only info | accessibility_suite |
| Guard state-machine corruption | guard_suite invariant fuzz |

## Known gaps (explicit)
* **No device or emulator tests.** Gesture feel, performance, fonts, safe-area insets, `NOTIFICATION_APPLICATION_PAUSED` / back-button on real Android
  are exercised only by synthetic events/notifications on desktop.
* The 5 viewport configs are headless layouts; no GPU rendering is asserted. Screenshots are reviewed by eye only.
* The reference search caps at 400 k states; 3–5 of every ~60 generated missions are skipped as "reference incomplete" (counted, not hidden).
* Generated missions are small (≤ 7×5) so exhaustive search is feasible; real missions (22×8) are validated against stored references and by A* only.
* No colour-vision simulation, no screen-reader test, no localisation test, no memory/battery profile.
* The engine's "ObjectDB instances leaked at exit" *warning* is printed at the end of headless runs (test nodes alive at `quit`); it is a warning, not an error.


## Portrait layout verification (0.11.0)
| Test ID | Area | Scenario | Setup | Action | Expected result | Automated/manual | Result | Evidence |
|---|---|---|---|---|---|---|---|---|
| UI-P1 | Layout | Every screen/page/sheet/tab at 393×852, 360×640, 360×800, 432×960, 800×1280, 360×640@1.2 | headless main scene | layout audit | no clipping/overlap, targets ≥ 48 px, text fits | automated | PASS (ui suite 70) | `tests/suites/ui_suite.gd` |
| UI-P2 | Layout | Negative controls | injected wide/overlap/tiny control | audit | each reported | automated | PASS | ui suite |
| UI-P3 | Navigation | Back chain plan → briefing → missions → chapters → menu | real UI | `_go_back()` | each returns to the previous logical screen | automated | PASS | ui suite |
| UI-P4 | Modals | Taps blocked under a page/bottom sheet | open sheet | tap board | no plan change | automated | PASS | ui suite |
| UI-P5 | Save banners | failed save / recovered / future version | FaultyFS | trigger | persistent banner with Retry/Dismiss, content shifts down | automated | PASS | save + ui suites |
| UI-M1 | Device | Touch, lifecycle, TalkBack on a phone | physical device | — | — | manual | NOT RUN | — |
| PERF-1 | Performance | Frame time on a named mid-range phone | device | — | — | manual | NOT RUN | — |
