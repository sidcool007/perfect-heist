# Changelog — Perfect Heist

## 0.11.1 — localisation groundwork, engineering hardening
- Player-facing text moved to a catalog (`assets/i18n/en.json`, `Strings.t/n`), pseudo-locale layout test, plural handling. English only; see `docs/LOCALISATION.md`.
- Tutorial wording updated for the portrait dock (it still mentioned a toolbar).
- Engineering: CI workflow, SDK consistency gate (build script now compile 36 / build-tools 36.0.0), doc/source consistency gate, baseline report, tick-order contract, solver state-key and adversarial tests, save recovery matrix, campaign graph tests, exploit matrix, colour-vision check. 1800+ checks.

## 0.11.0 — portrait-first UI, 12-mission campaign
- Portrait UI (393×852 dp baseline) replacing the landscape UI: main menu, chapters, mission list, briefing tabs, planning dock with undo/redo/clear confirmation, Actions list, replay with speed/seek/filters, event log, debriefs, Challenges, Settings categories, persistent save-recovery / future-version / failed-save banners. Spec palette, single sans family (Bebas only for the logo). Removed stamp/confetti animations.
- Save: structured `{ok, stage, message}` result; documents are validated before any write.
- Campaign: 12 missions in 3 chapters; optional per-mission challenges recorded separately and never affecting stars.
- New settings: volume, vision cones, guard paths, tick labels, high contrast, letter markers, haptics.
- Tests: 1671 checks; layout audit now 6 portrait configs at a 48 dp floor. Fixed: debrief buttons leaked each run.
- Docs: `docs/audit/*`, `docs/GAME_RULES.md`, `docs/missions/*`.

## 0.10.0 — UI/UX overhaul ("Blueprint noir")
- **Design system** (`DESIGN_SYSTEM.md`): tokens, two bundled OFL fonts (Bebas Neue + Barlow), themed button variations (Primary/Tool/Ghost/Card), timeline slider, toggles.
- **Art library**: ~30 SVG icons + 11 board sprites rasterised on demand (tested to produce real pixels).
- **Title screen**: animated blueprint heist, logo lockup, PLAY/CONTINUE. **Case files**: manila cards with blueprint map thumbnails, star stamps and locks.
- **HUD**: icon tool palette, display-face case title, amber EXECUTE key, styled timeline, icon run controls.
- **Board**: blueprint walls + depth, sprites for everything, crisp spotlight cone edges, **route drawn along the real walkable path** (was straight lines through walls).
- **Mission report**: rubber-stamp verdict, popping stars with rising chimes, icon checklist, shake + vibration on failure, confetti on 3★.
- **Motion layer**: press squish, screen fades, sheet rise, all off under Reduce motion. New icon, boot splash (no default engine splash).
- Briefing restructured (case number, star-rule cards); route chip no longer overlaps the toast; plain-text "camera camera" bug fixed; result sheet has a compact mode for short screens.
- 37 contrast pairs asserted (was 25); new `design_suite` (44 checks).

## 0.9.0 — Content, release pipeline, completed UX (branch `audit/pre-playtest-hardening`)
- **Campaign 5 → 7 missions:** *m5 The Penthouse* (two guards; the noisemaker is *required* for a clean run) and *m6 The Server Farm* (two cameras, four panels,
  two guards). Order by measured solver effort: m1 → m1b → m2 → m4 → m3 → m5 → m6. Authored with the new `tools/try_mission.gd`; stars/par derived from the solver.
  Found and fixed a fairness flaw: a guard patrol starting next to the entry made the first step a tick-0 contact.
- **Path preview (V-07):** pressing a cell shows the route a tap would add, or a red cross with the reason; the plan is never touched.
- **Release pipeline:** official Android SDK (`dl.google.com` allowed), JDK 17, Gradle AAB export, **target API 36** (Play's floor for new apps since 2026-08-31,
  confirmed on Google's page), minSdk 21, signed v1–v3, no permissions; `tools/android/build_release.sh` refuses a keystore inside the repo. Version 0.9.0 / code 3.
- **Art pass (procedural, original):** checker floor, wall faces + lips, shadows, gem target, door/padlock icons, masked player, guard eye, range-fading vision cones;
  all accessibility cues (hatching, `!`/`?`, text labels) retained and still test-pinned. Toast moved into the top-bar band (never over a board cell).
- **Audio:** original procedural sound design (`src/app/synth.gd`): bell/thud/alarm/fail/success voices; an 8-bar composed stealth loop (`src/app/music.gd`, A minor, 96 BPM)
  rendered on a background thread, own *Music* toggle, pauses with the app. 36 audio checks (deterministic, loop seam silent, no clipping). *How it sounds is not claimed.*
- **Presentation:** guards turn smoothly (45° at half-blend), green/red end-of-run wash (none under Reduce motion).
- **Tutorial:** first mission is coached by a pure step function of the plan (5 steps, top band, persists through transient messages, completes on first EXECUTE, toggle in Settings).
- **Store assets:** `docs/store/` icon, feature graphic, five 1920×1080 screenshots.
- **Player study (`PLAYER_STUDY.md`):** bots + newcomer walk-through found and fixed: spoiler briefing → opt-in tiered hints; engine jargon/coordinates in the debrief → plain
  wording (tested on every known failure); "tick" → "step"; **live route projection while planning** (+ red breakpoint marker); cut-off coaching text; fail sting cut by another sound.
- **Store readiness docs:** `docs/PRIVACY_POLICY.md`, `docs/STORE_LISTING.md` (age-suitability self-assessment for 9+, data-safety answers, listing text), `QUALITY_SCORECARD.md`.

## 0.8.0 — Pre-playtest hardening (branch `audit/pre-playtest-hardening`)
Findings and evidence: `PRE_PLAYTEST_READINESS_AUDIT.md`, `GAME_DESIGN_AUDIT.md`, `UI_UX_AUDIT.md`, `RELEASE_READINESS.md`, `TEST_MATRIX.md`.
- **A save integrity:** verified atomic saves, no destructive fallbacks, backup only from a valid primary, future-version lock, explicit v1→v2
  migration, per-section validation, persistent failure banner + Retry, debounced writes. Save format is now version 2.
- **B solver:** best-cost relaxation, goals returned when popped, complete noisemaker candidates (validated by `Simulation.throw_error`), `Guard.key()`
  includes detour content, status `solved|exhausted|limit`. Found by differential testing against an independent exhaustive BFS.
- **C input safety:** `MissionSchema`, strict `Mission.parse/load_file`, total plan/draft validation, structured errors, generated malformed-input tests.
- **D UI:** scrolling sheets with pinned actions, layout audit with negative controls, cached preview, single replay `seek()` (+ step back), pinch/pan
  zoom board (D-08), mission-unavailable handling.
- **E content:** explicit par/star policy (`intended`, `max_stars`), 3★ references for every mission, learning outcome in the briefing. m1 par 40→46,
  m4 par 47→60 (policy change, documented). m4 `noise_spots` removed (unused).
- **Accessibility:** explicit palette, measured contrast (25 pairs), accent EXECUTE button.
- **Campaign (E-03/E-04):** new mission *m1b The Archive* (locked door + keycard only); intel moved from Back Office to the Vault; order is now
  m1 → m1b → m2 → m4 → m3; teaching-order and effort-monotonicity are tested.
- **E-05/E-09:** cameras accept `panels`; Back Office and The Vault get a second (key-room) panel found by solver scan; par slack = max(4, 10 %).
  The Vault: key-room panel = 3★ route (51 ticks), obvious lobby panel = valid 2★ route (75). Par: m1 47, m1b 46, m2 50, m4 62, m3 57.
- **Presentation:** actors glide between ticks (+ Reduce motion setting), red rings on the detection/contact tick, press highlight, toast moved off the map,
  "How to play" sheet, menu shows total stars and what each mission teaches, 80 px buttons (audit floor 72 px). Guards-warning-guards (G-05) deliberately deferred.
- Defects in my own tests fixed (T-01…T-04). **1255 checks, 0 failed** (was 309 at the start of the audit).

## 0.7.0 — Mobile-first UI
- The desktop side-panel layout was wrong for a phone game. New layout: full-screen board, top bar, bottom scrolling toolbar
  (72 px targets, 26 px text, big slider grabber), modal sheets (briefing, steps, intel, debrief, settings), toast messages that
  auto-dismiss, safe-area insets, opaque sheets.
- Android lifecycle: back button (sheet -> menu -> quit), save on pause/focus-out/close, per-mission plan drafts restored after the
  app is killed; stale or illegal drafts are discarded. Steps sheet can remove a step (refused if later steps depend on it).
- Checked at 1280x720, 2400x1080 (20:9), 1600x1200 (4:3) and 960x540 renders. Bugs found by looking: transparent sheets, toast off
  the right edge on narrow screens, toast covering the map. 309 checks.

## 0.5.1 — Android
- Export preset (arm64, landscape sensor rotation, GL Compatibility renderer, no permissions beyond the debug template's),
  original generated app icon, `tools/android/` scripts (SDK-less signer shim, templates, build). APK builds, verifies (v2) and
  its exported data boots on desktop. UI text is plain ASCII (the bundled font lacks star/check glyphs). Stretch aspect `expand`.

## 0.5.0 — Campaign, stars, saves, sound, touch layout
- Three-star model (`objectives.gd`): extract / never seen / unseen within par. Par = solver's fastest *unseen* plan + 4;
  the solver proves a 2-star route exists in every mission. Speed cannot buy stars (m3's fastest route is seen = 1 star).
- Campaign menu with locks, stars, best ticks; versioned atomic saves with .bak recovery (`save_manager.gd`).
- Procedural original sound effects driven by resolved events; interface-size, sound, playback-speed settings.
- Result screen: star criteria, event list to jump the replay to key moments; per-mission hints.
- 56px touch targets. Bug found by test: stale menu nodes kept old names after rebuild. Test harness now fails if the async UI
  tests abort. 246 checks.

## 0.4.0 — Equipment
- Noisemaker (`throw`), validator/solver/planner/UI support, mission `m4_loading_dock` (solvable with and without it). 192 tests.

## 0.3.0 — Guard state machine, A* solver
- Guards now freeze while they see you, and investigate (walk to last-seen cell, search 2 ticks, return to patrol) when they
  lose sight with suspicion left. Deterministic, always terminates. Board shows `!` / `?` glyphs.
- Rule change invalidated old reference plans (m1 needed 36 ticks, was 29); reference solutions regenerated from the solver and
  m3 given a second, panel-based approach. m1 naive plan now fails as `detected` rather than `contact`.
- Solver rewritten from BFS to A*: m1 solves in ~1k states instead of >150k (the old search could not finish once guards had
  more states); proves static unsolvability instantly. Result reports `exhausted`.
- Test I wrote first was vacuous (guard faced away); caught by asserting its precondition and fixed.
- 175 tests.

## 0.2.0 — Milestone 3 content + playable UI
- Cameras (rotation, blind phases, panel disable), doors, locked doors and keycards; key-aware pathfinding/validation.
- Missions `m2_back_office` and `m3_vault`, each with reference solutions, known failures and alternative-approach checks.
  Design fix: m3's first camera made the panel mandatory; added a blind phase so timing also works.
- Solver ~13x faster (clone no longer rebuilds patrol paths); solver/test data now per mission (`alt_bans`).
- Godot UI: board renderer with vision overlays, planner (tap-to-route + actions), patrol scrubber, execution playback, debrief.
- Fixes found by running it: debrief format-string bug for camera detections; trace seek past the end; dropdown not syncing.
- 160 tests (was 80), incl. planner, preview-vs-sim agreement and a UI smoke test.

## 0.1.0 — Milestone 1 core
- Tick-based deterministic simulation: map grid, BFS pathfinding, cone + Bresenham line-of-sight vision, looping guard
  patrols, suspicion-meter detection, contact rule, fixed update order.
- Structured plans, rule-based plan validator with explanatory errors, executor producing events, replay trace and debrief.
- Exhaustive solver used as a mission validator (solvable; solvable with either doorway banned).
- Mission `m1_gallery` with 3 reference solutions and 1 known-failure plan.
- 80 headless tests. Design fix during build: first guard patrol let the naive shortest path win; patrol and vision were
  retuned until the naive path failed while all intended approaches stayed solvable.
