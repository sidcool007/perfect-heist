# Perfect Heist

Offline-first tactical heist planning puzzle (Godot 4.3 / GDScript). Plan a route, watch it run, learn from why it failed.
Design source: the Perfect Heist GDD; decisions in [SSOT.md](SSOT.md).

## Status
Playable prototype with four solver-validated missions, a mobile-first landscape UI (pinch-zoom board), versioned crash-safe saves, strict input
validation, and a measured pre-playtest audit. **Not yet run on a real Android device** and **not human-playtested**; see
[PRE_PLAYTEST_READINESS_AUDIT.md](PRE_PLAYTEST_READINESS_AUDIT.md) for the verdict and [IMPLEMENTATION_ROADMAP.md](IMPLEMENTATION_ROADMAP.md) for what is left.

![Menu with progress and lessons](docs/screenshots/phone_menu.png)
![Planning, with pinch-zoom for precise taps](docs/screenshots/phone_zoom.png)
![The detection moment, ringed](docs/screenshots/phone_alert.png)
![How to play](docs/screenshots/phone_help.png)
![Campaign](docs/screenshots/phone_menu.png)

## Play (mobile-first, landscape)
Built for phones: the board fills the screen, actions live in a thumb-reachable bottom toolbar (72 px targets), and briefing /
plan steps / intel / debrief are full-screen sheets. Drag the slider to study patrols, tap the map to add moves, use the toolbar
for waits, keycard, camera, noisemaker and intel, then EXECUTE. Landscape is deliberate: the maps are wide, and landscape keeps
a tap target about 8 mm. Android back button closes a sheet, then leaves the mission, then the app; your unfinished plan is
saved on every change and when the app is backgrounded, so a killed app resumes where you left off. On desktop the same UI
works with the mouse.

## Android APK
A signed **debug** APK (arm64, landscape, offline: no INTERNET permission) builds with:
```
tools/android/setup_android_env.sh                       # once: signer shim, debug keystore, export templates (~1 GB), Godot settings
GODOT=/path/to/godot-4.3 tools/android/build_apk.sh     # -> build/perfect-heist-debug.apk
```
Sideload with `adb install build/perfect-heist-debug.apk` or copy it to the phone (allow "install unknown apps").
**Status: built, signature-verified (v2) and boot-tested from exported data on desktop; NOT yet run on a real Android device.**
APKs are v2-signed only (Android 7.0+/API 24+); the debug key is for testing, not for the Play Store. If you have a real
Android SDK, point Godot at it instead and skip the shim (you then get v1-v3 signing and older-device support).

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
- `missions/` — external JSON missions (`m1_gallery`, `m2_back_office`, `m3_vault`, `m4_loading_dock`).
- `tests/run_tests.gd` — unit, integration, determinism and mission tests.
