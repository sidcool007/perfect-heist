# Perfect Heist — Game Rules (player-facing and engine-facing)

> **Last verified against commit `2657496` (0.11.0).** Volatile facts here are owned by source or by the document named in `docs/SOURCE_OF_TRUTH.md`.

Source of truth for behaviour is `src/sim/*` (authoritative) and `SSOT.md` (approved requirements). This page states the rules a player can rely on.

## Goal and stars
Take the target (T) and leave through the exit (X). The keycard (K) opens the locked door (L); normal doors (D) never lock but block sight.
- ★ Extract with the target. ★★ Never be seen (no watcher ever started seeing you). ★★★ Unseen **and** finished within the mission's par.
- Par = the slowest *intended* approach's fastest unseen route + max(4 ticks, 10 %) — derived by the solver, enforced by `content_suite`.
- **Optional challenges** (Minimalist, Never Idle, Hands Off the Panel, No Distractions) are recorded separately and **never** change stars, unlocking or par.

## Time
One tick = one step. Everything is deterministic: the same plan always gives the same result (no random numbers in the simulation).
Fixed order each tick: (1) your action, (2) guards then cameras move, (3) contact check, (4) perception and suspicion, (5) objectives, (6) trace, (7) terminal check (detection beats an exit on the same tick).

## Actions (and what the dock offers)
MOVE (tap the map: the game walks the shortest legal path), WAIT 1/2/3/5/10, NOISE (throw the noisemaker ≤ throw_range tiles), and — only where they work — KEYCARD, TAKE TARGET (takes `acquire_ticks` ticks), DISABLE <camera> (at its panel), EXIT. Impossible actions are hidden, never greyed-out guesses.

## Watchers
- **Guard** (red): follows a fixed patrol loop; the red cone is its view (range `vision_range`, blocked by walls and doors).
- **Camera** (blue): rotates through fixed facings, holding each for `hold` ticks; the blue cone is its view. It can be disabled at either of its panels.
- **Suspicion**: each tick a watcher sees you, its meter rises; when it reaches `suspicion_threshold` (3) you are detected and the mission fails. ! = staring at you, ? = investigating your last known position. Guards within `close_range` cells make contact = immediate failure.
- **Noise**: a thrown noisemaker pulls guards within `noise_radius` to investigate the landing cell, then they return to their patrol. Cameras ignore noise.
- **Intel**: each mission may give intel points. Unknown patrols/sweeps are hidden on the timeline until investigated; intel never reveals hidden information you did not spend points on.

## Balance notes (measured, not guessed)
- Every mission has ≥ 2 genuinely different fastest routes across its intended approaches (`content_suite`).
- A faster-but-seen route never out-earns the clean route (speed cannot buy stars).
- Noisemaker vs camera: the noisemaker solves *guards*; a camera is solved by a panel or by timing its sweep. No mission requires the noisemaker against a camera.
- Solver-verified: every intended approach can earn three stars; fallback approaches state their best possible stars.

## What the UI must never do
The UI reflects simulation state and never simulates on its own: the planning projection, replay, debrief and event log are all produced by `Planner`/`Executor` results.
