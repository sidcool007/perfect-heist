# Known issues and open decisions — Perfect Heist

> **Last verified against commit `2657496` (0.11.0).** Volatile facts here are owned by source or by the document named in `docs/SOURCE_OF_TRUTH.md`.

## Not verified (no evidence yet)
- Planning enjoyment, readability of guard vision, retry motivation: need a UI and human playtests (GDD §23, §24).
- Android: the debug APK has never been installed on a device or emulator (none available in the build environment), so touch
  behaviour, performance, font rendering and lifecycle (pause/resume) are unverified. The UI maps touch to mouse events.
- APK signing is v2-only (apksig 2.3.0 from Maven Central cannot do v1 on JDK 17+): needs Android 7.0+. Debug key only; there is
  no release keystore, no Play Store packaging (AAB), no store listing.

## Limitations
- Solver: A* is fast on solvable missions (m3 ~18k states) but proving a non-trivial mission *unsolvable* still means exhausting the space and may hit the state cap (`exhausted` is false then; treat as unknown).
- Bresenham LOS is not symmetric (guard→cell is authoritative); diagonal corner cases follow Bresenham, not "permissive" LOS.
- Guards freeze/investigate but there is no PURSUE/SEARCH-area phase, alert propagation between guards, or hearing; ALERT ends the mission.
- Freeze-on-sight makes any sighting costly; missions were retuned only via the solver, not human feel. Difficulty is unvalidated.
- Two guards alerting in the same tick: only the first (index order) is reported as the cause; both detection events are logged.
- `move_to` uses a fixed shortest path; routes needing a specific longer path must be expressed with intermediate waypoints.
- Replay: execution playback with pause/step/speed exists; no event-by-event jump list or guard-state inspector yet.
- **Portrait only (0.11.0).** Wide maps are shown turned 90° on the tall board when that gives larger cells; pinch/± zoom and pan exist. Touch sizes (≥ 48 dp) are audited in layout tests, not with fingers.
- Sound is simple procedural tones (no music); no intelligence-points system (equipment is only the noisemaker).

## Open design decisions
- Whether contingency tokens (GDD §11) ship: requires the A/B experiment in Milestone 4.
- Whether close-range doubling (+2) is understandable to players; revisit after playtests.


## Audit status (historical, 0.9.0 — see `docs/audit/` for 0.11.0)
Open items are tracked with IDs in `PRE_PLAYTEST_READINESS_AUDIT.md`, `GAME_DESIGN_AUDIT.md`, `UI_UX_AUDIT.md` and `RELEASE_READINESS.md`; the
ordered plan is `IMPLEMENTATION_ROADMAP.md`. Headline open items: **R-03** (never run on a device), **G-05** (no alert propagation — deferred on purpose), no screen-reader support (X-06), economy tuning
(E-06/E-08) and campaign length (12 missions) need player data. Release signing, AAB and API-36 targeting are done (see `RELEASE_READINESS.md`). A capped
search reports `status=limit` and is never treated as proof of unsolvability.

## 0.11.0 additions
- Portrait UI was verified from renders of the running build (xvfb/OpenGL) and a layout audit, **not on a device or by human players**.
- Not built because no real data backs them: Achievements, Daily challenges, timers, rewards (spec addendum B).
- The planning screen keeps a timeline slider that the portrait spec does not list (core "read the patrol" tool).
- Five new missions (`m7_rooftop`, `m8_night_gallery`, `m9_control_room`, `m10_loading_bay`, `m11_finale`) are solver-validated but never human-tested; per-mission solver effort is not monotone (chapter medians are).
- Performance on a named device, physical-device install/lifecycle, TalkBack: **NOT RUN**.
