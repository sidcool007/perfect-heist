# Known issues and open decisions — Perfect Heist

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
- Landscape only (deliberate: wide maps). Portrait is not supported. Touch sizes follow common guidance but were checked on renders, not fingers; no pinch-zoom, so very wide maps stay small on small phones.
- Sound is simple procedural tones (no music); no intelligence-points system (equipment is only the noisemaker).

## Open design decisions
- Whether contingency tokens (GDD §11) ship: requires the A/B experiment in Milestone 4.
- Whether close-range doubling (+2) is understandable to players; revisit after playtests.


## Audit status (0.8.0)
Open items are tracked with IDs in `PRE_PLAYTEST_READINESS_AUDIT.md`, `GAME_DESIGN_AUDIT.md`, `UI_UX_AUDIT.md` and `RELEASE_READINESS.md`; the
ordered plan is `IMPLEMENTATION_ROADMAP.md`. Headline open items: **E-03** (m2 teaches 5 mechanics at once), **E-05** (m2/m3 have one stealth
approach), **R-03** (never run on a device), **R-01/R-02** (debug-signed, v2-only, no release keystore/AAB), **G-05** (no alert propagation),
**V-02** (no animation). The older "solver may hit the state cap" note is superseded: a capped search now reports `status=limit` and is never
treated as proof of unsolvability.
