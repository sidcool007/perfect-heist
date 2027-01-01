# Perfect Heist — Single Source of Truth (design decisions)

> **Last verified against commit `2657496` (0.11.0).** Volatile facts here are owned by source or by the document named in `docs/SOURCE_OF_TRUTH.md`.

Source spec: PERFECT_HEIST_GDD_Claude_Code_Spec.md v1.0 (owner-supplied; not stored in the repo). This file records the decisions made where the
GDD left choices open. Changing any rule below can change mission outcomes: update tests and `CHANGELOG.md` with it.
This project began inside the Cricket Tactix repository and was moved to its own repository; it is unrelated to Cricket Tactix.

## Stack
Godot 4.3 / GDScript. The simulation (`src/sim/`) is pure `RefCounted` scripts: no nodes, scenes, timers or wall-clock use,
so it runs headless and animation can never affect outcomes. Mission data is external JSON (`missions/`).

## Time model (decision)
Discrete ticks. Per tick the player performs exactly one primitive action: move one orthogonal tile, wait, acquire (progress),
or exit. Guards advance one patrol cell per tick.

## Fixed update order per tick
1. Resolve player action. 2. Advance guards (index order). 3. Contact check. 4. Perception + suspicion (index order, post-move
positions). 5. Objectives. 6. Record trace. 7. Terminal check (detection fails the mission even on an exit tick), `tick += 1`.

## Occupancy and contact (decision)
No shared tiles. Player entering a guard's cell, or a guard entering the player's cell (including swaps), is `contact`, an
immediate, explicitly reported failure. Player movement resolves before guard movement.

## Vision (decision)
A guard sees a cell if it is within a 90° cone on the grid (`forward > 0`, `lateral <= forward`), `forward <= vision_range`,
and Bresenham line of sight from guard to cell crosses no wall (endpoints excluded). Facing = direction of the guard's last move.
Guards never see through walls. The on-screen overlay must use `Vision.visible_cells`, the same function detection uses.

## Detection (decision)
Each guard has a suspicion meter. Seen: `+1` per tick, `+2` if Manhattan distance <= `close_range` (default 2).
Unseen: `-1` per tick (floor 0). Reaching `suspicion_threshold` (default 3) = ALERT = mission failure. States: PATROL (0),
SUSPICIOUS (>0), ALERT (>= threshold). No hidden instant detection: the close-range rule is a documented multiplier.
No randomness anywhere in the simulation.

## Guard behaviour (Milestone 3.5)
States are derived from guard data: PATROL, SUSPICIOUS (currently sees the player: the guard FREEZES, facing unchanged),
INVESTIGATE (detour), ALERT (suspicion >= threshold = failure). When a guard loses sight with suspicion still > 0 it walks
(BFS, key-aware) to the cell where it last saw the player, searches there 2 ticks, walks back to the patrol cell it left and
resumes the loop. Detours are finite, so search always terminates. Update order: guards act in step 2 from last tick's
perception, so a guard reacts one tick after it sees you. Not yet modelled: alert propagation between guards, hearing/noise.

## Equipment: noisemaker (Milestone 3.6)
`equipment.noisemaker` = stock. `throw` costs 1 tick, needs a floor cell within `throw_range` (Manhattan, default 6); every guard
within `noise_radius` (default 8) of that cell that is not already alerted starts an investigation of it (same detour as a
sighting). Missions may list `noise_spots` to bound the solver's search. `m4_loading_dock` proves it is a choice, not a
requirement: solvable with the noisemaker (42 ticks) and without (52).

## Persistence (v2) — see `src/app/save_manager.gd`
Save format version **2**: `{version, missions{id:{stars,best_ticks}}, drafts{id:{actions,revealed,intel_left}}, settings{ui_scale,speed,sound}}`.
v1 → v2 is an explicit migration (adds `drafts`). Writes are temp-file → read-back verify → backup rotation (only from a fully valid primary) →
atomic rename; the primary is never deleted; every filesystem return code is checked. A save from a **newer** version is never modified
(read-only mode with a persistent warning). Sections are validated independently. Writes are debounced (0.7 s) except results/back/pause/Retry.

## Solver semantics — see `src/sim/solver.gd`
A* with best-cost relaxation; goals are queued and returned only when popped (so the first solution is optimal); heuristic admissible and
consistent; candidate generation complete (a noisemaker may be thrown at **any** cell `Simulation.throw_error` accepts). Result `status`:
`solved` | `exhausted` (whole reachable space searched ⇒ **proven** unsolvable) | `limit` (stopped by the state cap ⇒ **unknown**).
`Guard.key()` includes the detour's content: any new state that affects the future must be added to `state_key()`.

## Input safety — see `src/sim/mission_schema.gd`
All external mission data passes `MissionSchema.validate()` before any object is built; errors are `{code, path, message}`; unknown fields are
rejected. Plans/drafts are validated by `PlanValidator.validate_detailed()` which is total over malformed input.

## Stars and par policy (`tools/analyze.gd --write-par`)
1★ extract with the target · 2★ also never seen · 3★ also within `par_ticks`. **par = slowest *intended* approach's fastest unseen route + max(4 ticks, 10 %).**
Each `alt_bans` entry declares `intended` and a solver-derived `max_stars`; approaches that cannot be stealthy are *fallbacks* with their true cap.
Speed cannot buy stars (a seen route earns 1★ however fast). The rule is regression-tested (`content_suite`).

## Cameras and panels
A camera is disabled permanently by a `disable` action while the player stands on any of its panel cells (`panels`, a list of 1-4 cells; the older single `panel` is still accepted). Panels are drawn as `P`.

## Presentation rules
Playback glides actors between ticks only during continuous play (never on steps/jumps) and never when **Reduce motion** is on. The tick on which a guard/camera detects or touches
the player is ringed in red with a line to the detecting watcher. The menu shows total stars and each mission's learning outcome; the *How to play* sheet explains every symbol.

## Touch input
The board supports pinch / wheel zoom (1–3×) and drag-pan with clamping; a tap fires on release only if the pointer moved less than 14 px and no
pinch occurred. Zoom resets when a mission loads. Measured cell size without zoom is 2.7–5.9 mm on assumed phone sizes (see `UI_UX_AUDIT.md`).

## Plans
Structured actions: `move_to` (shortest path, fixed N,E,S,W tie-break), `wait`, `acquire` (needs `acquire_ticks` ticks on the
target), `exit` (needs the target). The validator rejects only rule violations (walls, unreachable cells, off-target acquire,
exit before target, no termination), never plans that merely differ from a reference solution.

## Mission validation
Each mission ships reference solutions (must succeed with stable tick counts; regenerate with `tools/analyze.gd <id> --write-refs`
after any rule change and review the diff), known failures (must fail with a given cause), and is checked by `Solver`
(A* over tick states with an admissible distance heuristic; the first solution found is a fastest one): solvable, and solvable with each doorway banned in turn,
proving multiple approaches.

## Failure explanation
Every failure has a structured `cause` and a debrief: what failed, first sighting, detection timeline, a non-spoiler suggestion.

## Security systems (Milestone 3)
- **Cameras**: fixed position (usually a wall cell), rotate through `facings`, `hold` ticks each, same cone/LOS/suspicion rules as
  guards. A facing into a wall is a blind phase. Optional `panel` cell: standing there, a `disable` action turns the camera off
  permanently (its suspicion resets).
- **Doors**: `D` blocks sight, walkable. `L` locked: blocks sight, impassable for the player until the keycard is held; guards pass.
  `K` keycard: `pickup` standing on it. The validator and pathfinding are key-aware.
- Detection reports whether a guard or a camera caused it (`kind`).

## Missions
`m1_gallery` (patrol, line of sight), `m2_back_office` (door, keycard, camera + panel, corridor guard), `m3_vault`
(two guards, camera, keycard, locked vault). All declare reference solutions (stable tick counts), known failures and
`alt_bans` (approaches that must stay solvable). A mission must not require a single hidden approach: m3's camera has a
blind phase so timing is a valid alternative to the panel.

## Front end
`src/ui/` (board renderer + main screen) and `src/app/` (Planner, Preview) are presentation/controller only. Planner validates
every action before accepting it. Vision overlays call the simulation's own `Vision.visible_cells`. Plan phase has a tick
scrubber (study patrols/cameras with no player), execution plays the recorded trace with pause/step/speed, then a debrief.
Coverage is shown by hatching as well as colour; guards are triangles pointing at their facing.

## Deferred (per GDD §2/§11/§17)
Intelligence points, contingency tokens (needs A/B experiment), hiding, multiple characters,
replay UI, campaign, saves, procedural missions, UI/audio, Android export.
