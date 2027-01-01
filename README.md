# Perfect Heist

> **Last verified against commit `2657496` (0.11.0).** Volatile facts here are owned by source or by the document named in `docs/SOURCE_OF_TRUTH.md`.

Offline-first tactical heist planning puzzle (Godot 4.3 / GDScript) with a "blueprint noir" look: see [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md). Plan a route, watch it run, learn from why it failed.
Design source: the Perfect Heist GDD; decisions in [SSOT.md](SSOT.md).

## Status
Playable prototype with twelve solver-validated missions in three chapters, a portrait-first mobile UI (pinch-zoom board), versioned crash-safe saves, strict input
validation, and a measured pre-playtest audit. **Not yet run on a real Android device** and **not human-playtested**; see
[PRE_PLAYTEST_READINESS_AUDIT.md](PRE_PLAYTEST_READINESS_AUDIT.md) for the verdict and [IMPLEMENTATION_ROADMAP.md](IMPLEMENTATION_ROADMAP.md) for what is left.

![Title screen](docs/screenshots/title.png)
![Case files](docs/screenshots/cases.png)
![Planning](docs/screenshots/plan.png)
![Running a plan](docs/screenshots/run.png)
![Mission report](docs/screenshots/report_success.png)

## Play (mobile-first, portrait)
Built for phones held upright (393 dp baseline). Campaign → chapter → mission → briefing → planning board. Drag the timeline to study patrols,
tap the map to add moves, use the dock (MOVE, WAIT, NOISE, MORE plus contextual KEYCARD / TAKE TARGET / DISABLE / EXIT), then EXECUTE and watch the
replay (step, speed, seek, event log). Pressing a map cell previews the route a tap would add (a red cross if it would be refused). The Android back
button returns to the previous logical screen; your unfinished plan is saved on every change and when the app is backgrounded. On desktop the same UI works with the mouse.

## Android release build (Play-ready bundle)
`tools/android/build_release.sh` builds a **signed AAB (target API 36, minSdk 21, no permissions)** and a signed APK, then verifies them (apksigner v1–v3,
zipalign, jarsigner, manifest). It needs the official Android SDK (`dl.google.com`), JDK 17, your own release keystore (never committed; the script
refuses a keystore inside the repo) and Godot 4.3 with its export templates — see the header of the script. Google Play requires **API 36 for new apps
since 31 Aug 2026** (checked against the Play help page on 2026-12-31); Godot 4.3's Gradle template was patched to compile/target 36 by the script.
The non-Gradle debug APK flow (`setup_android_env.sh` + `build_apk.sh`) still exists for quick local installs but targets API 34 and is v2-signed only.
**Status: builds and verifies on Linux; NOT yet installed or run on a real Android device** (see [RELEASE_READINESS](RELEASE_READINESS.md)).
Store material: [docs/STORE_LISTING.md](docs/STORE_LISTING.md) (age-suitability answers, data-safety, listing text) and
[docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md). Quality rubric and scores: [QUALITY_SCORECARD.md](QUALITY_SCORECARD.md).

## Audit documents
[PRE_PLAYTEST_READINESS_AUDIT](PRE_PLAYTEST_READINESS_AUDIT.md) · [GAME_DESIGN_AUDIT](GAME_DESIGN_AUDIT.md) · [UI_UX_AUDIT](UI_UX_AUDIT.md) ·
[RELEASE_READINESS](RELEASE_READINESS.md) · [TEST_MATRIX](TEST_MATRIX.md) · [IMPLEMENTATION_ROADMAP](IMPLEMENTATION_ROADMAP.md)

## Run the tests
```
GODOT=/path/to/godot-4.3 ./run_tests.sh      # or put `godot` on PATH
```
Godot 4.3 headless is all that is needed. `tools/analyze.gd <mission_id>` runs the solver, alternatives and reference plans for a mission (use it to author missions);
`tools/mobile_shot.gd` renders screenshots at any resolution (`xvfb-run godot --path . --rendering-driver opengl3 --resolution 2400x1080 -s res://tools/mobile_shot.gd -- <outdir> <tag>`).

## Layout
- `src/sim/` — `map_grid`, `pathfinding`, `vision`, `guard`, `camera`, `mission`, `simulation` (authoritative engine), `plan`,
  `plan_validator`, `executor` (run + debrief), `solver` (automated mission validation).
- `src/app/` planner + preview controllers; `src/ui/` board renderer and main screen.
- `missions/` — external JSON missions (`m1_gallery`, `m1b_archive`, `m2_back_office`, `m4_loading_dock`, `m3_vault`, `m5_penthouse`, `m6_server_farm`, in campaign order).
- `tests/run_tests.gd` — unit, integration, determinism and mission tests.
