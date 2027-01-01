> Controlling execution plan supplied by the owner (baseline commit c73351c). Copied verbatim below; progress is tracked in `docs/audit/`.

# PERFECT HEIST

# Master Audit and Execution Plan

**Controlling implementation specification for Claude Code**

-   Repository: `https://github.com/sidcool007/perfect-heist`
-   Branch audited: `main`
-   Audit baseline: commit `c73351c290ac760781a05dfc10ab6bc69dd3c4c6`
-   Baseline version: `0.11.0`
-   Date: 1 January 2027
-   Status: **Pre-playtest master plan**
-   Product orientation: **Portrait-first Android mobile game**
-   Primary objective: Build a distinctive, reliable, polished tactical
    stealth puzzle game that can compete credibly on Google Play.

------------------------------------------------------------------------

## 0. Instructions to Claude Code

This document is the controlling work plan for the next development
cycle. Read it completely before editing the repository.

### 0.1 Non-negotiable operating rules

1.  Inspect the current repository before changing anything. The
    baseline commit above is a reference, not permission to assume the
    branch has not changed.
2.  Run `git status`, `git log`, inspect the current branch and record
    the starting commit. Never overwrite or discard user work.
3.  Read `SSOT.md`, `GAME_DESIGN_AUDIT.md`, `UI_UX_AUDIT.md`,
    `PRE_PLAYTEST_READINESS_AUDIT.md`, `PLAYER_STUDY.md`,
    `QUALITY_SCORECARD.md`, `KNOWN_ISSUES.md`, `TEST_MATRIX.md`,
    `RELEASE_READINESS.md`, `DESIGN_SYSTEM.md`,
    `IMPLEMENTATION_ROADMAP.md`, `docs/GAME_RULES.md`,
    `docs/RELEASE_CHECKLIST.md`, `docs/STORE_LISTING.md`,
    `docs/PRIVACY_POLICY.md`, and all relevant `docs/audit/` files
    before implementation.
4.  The current implementation, tests, mission JSON, documentation and
    screenshots are evidence. They are not automatically correct. Verify
    each claim against source and reproducible results.
5.  Do not replace deterministic simulation with uncontrolled
    randomness. Determinism is a core product differentiator.
6.  Do not change game rules, solver semantics, save schema, mission
    format, UI navigation or Android configuration without identifying
    affected dependencies and adding regression tests.
7.  Do not add features simply because they are listed as ideas in this
    plan. First demonstrate that they improve the core game, fit the
    design and can be tested.
8.  Do not delete, rewrite or silently supersede historical audit
    evidence. Archive it with a clear status and date.
9.  Do not claim a test passed unless it was run in this working tree
    and its output was inspected. Do not claim Android validation
    without a real device or a clearly identified emulator.
10. Do not claim that a game is fun, balanced, intuitive, accessible,
    retaining or commercially successful without player evidence.
11. Preserve portrait orientation. Landscape is not an acceptable
    fallback or target layout.
12. Keep the game playable offline unless the owner explicitly approves
    a change to that product requirement.
13. Do not add ads, subscriptions, pay-to-win, forced account creation,
    online multiplayer or analytics SDKs without a separate product,
    privacy, security and business review.
14. Avoid scope expansion. Complete and verify a phase before beginning
    dependent phases.
15. Never mark an item complete based only on code existing. Completion
    requires the acceptance evidence specified below.

### 0.2 Required first response

Before making changes, return: - Current branch and commit SHA. -
Whether the worktree is clean. - Repository version. - Existing test
command(s) and whether Godot is installed. - Existing CI workflow
status. - Exact current mission count and mission IDs, read from the
actual content loader/source. - Current Android export configuration and
build-script SDK values. - List of documents that conflict with current
source. - A dependency-aware execution order. - Any finding in this
document that is already fixed, no longer applicable or contradicted by
current source.

Do not blindly implement stale findings. If the branch advanced after
the baseline, re-audit and update this plan's finding status before
changing code.

------------------------------------------------------------------------

## 1. Product definition and success criteria

### 1.1 Core product promise

Perfect Heist is a portrait-first, deterministic tactical stealth puzzle
game. The player studies a security environment, constructs a plan,
executes it, observes the consequences and improves the plan.

The intended player fantasy is:

> I understand the security system, devise a clever plan, and execute a
> clean heist through foresight rather than reflexes.

The game must not drift into a generic real-time action game, generic
idle game, generic card battler or a feature-heavy strategy game that
dilutes this promise.

### 1.2 Core loop

1.  **Understand:** Read the mission objective, map, known security
    information and constraints.
2.  **Plan:** Queue legal actions and inspect their predicted
    consequences.
3.  **Validate:** Identify invalid actions, impossible routes and known
    risks before execution.
4.  **Execute:** Run the deterministic simulation with clear feedback
    and player control over playback.
5.  **Learn:** Understand the exact cause of detection, failure or lost
    score.
6.  **Improve:** Edit the plan, try another route, earn mastery
    objectives and progress.

Every screen, mechanic and progression feature must strengthen one or
more of these six steps.

### 1.3 Product principles

-   Deterministic and explainable simulation.
-   Meaningful planning decisions.
-   Fair and legible failure.
-   Multiple viable solutions where mission design supports them.
-   Strong portrait usability.
-   Fast retries and low friction.
-   Offline-first single-player experience.
-   Content quality over content volume.
-   Premium-feeling presentation without visual clutter.
-   No deceptive monetisation or artificial frustration.

### 1.4 Definition of "top tier"

"Top tier" is not a score Claude can award itself. It requires evidence
across: - Game quality and differentiation. - Technical reliability. -
Usability and accessibility. - Content depth and replayability. - Player
satisfaction and retention. - Store conversion and review quality. -
Release compliance and support.

Use three separate scorecards: 1. **Desk-auditable engineering
scorecard** --- code, tests, builds, static UI and content checks. 2.
**Human playtest scorecard** --- comprehension, enjoyment, fairness,
difficulty, perceived polish. 3. **Live product scorecard** ---
acquisition, conversion, retention, crash-free users, reviews and
support.

Never combine these into one unqualified "9/10" rating.

------------------------------------------------------------------------

## 2. Baseline findings and evidence discipline

The following are known baseline observations from commit
`c73351c290ac760781a05dfc10ab6bc69dd3c4c6`. Reconfirm all of them before
action.

### 2.1 Known baseline facts

-   Repository version is `0.11.0`.
-   Campaign is reported as 12 missions across three chapters. Verify
    against the actual mission registry and unlock graph.
-   The repository reports 1,671 automated checks and zero failures.
    This is a repository claim until the exact test command is rerun and
    output captured.
-   Portrait screenshots exist under `docs/screenshots/portrait/360x640`
    and `docs/screenshots/portrait/393x852`.
-   Project settings use a portrait orientation and a 393 × 640 base
    viewport.
-   Android export preset and release build script appear to disagree on
    SDK values: target SDK is documented as 36, while the script patches
    compile SDK/build-tools to 35. Confirm exact effective values.
-   Historical documents retain landscape-era statements and a
    seven-mission description despite current portrait configuration and
    the reported twelve-mission campaign.
-   Some test-count summaries and detailed suite counts may disagree.
-   CI workflow evidence was not found in the previous repository
    inspection. Recheck actual `.github/workflows` tree and GitHub
    Actions before declaring CI absent.
-   The latest scorecard reports strong simulation/save/input scores but
    lower campaign, visual, audio and Android readiness scores. Treat
    these as self-assessments, not independent certification.
-   The latest screenshots are static captures. They do not prove
    physical-device layout, input comfort, safe areas, frame pacing or
    accessibility.

### 2.2 Evidence labels

Every finding and completion claim must use one of these labels:

-   **CONFIRMED:** Reproduced directly from current source, test, build
    or device.
-   **REPORTED:** Stated in repository documentation but not
    independently reproduced.
-   **INFERRED:** Strongly suggested by source or design, but not yet
    reproduced.
-   **UNKNOWN:** Evidence is missing.
-   **PLAYER-DEPENDENT:** Cannot be resolved without human testing.
-   **NOT APPLICABLE:** Verified not to apply to the current product.

Each finding must include: - ID. - Severity. - Evidence label. - Exact
file(s), function(s), mission ID(s) or test(s). - Reproduction steps or
evidence command. - User/player impact. - Required correction. -
Acceptance criteria. - Regression coverage. - Status and commit that
resolves it.

Do not convert UNKNOWN into PASS.

------------------------------------------------------------------------

## 3. Severity and priority model

### P0 --- Release-blocking correctness or safety

Examples: data loss, corrupt saves, impossible-to-complete mission,
crash, incorrect simulation, release signing failure, privacy breach,
misleading store disclosure.

### P1 --- Core experience blocker

Examples: planning interaction confusing, mission difficulty unfair,
major gameplay exploit, onboarding failure, severe performance issue,
unreadable UI.

### P2 --- High-value quality improvement

Examples: weak mission variety, insufficient replay value, poor
feedback, visual inconsistency, incomplete accessibility.

### P3 --- Post-launch or optional opportunity

Examples: user mission editor, online features, additional modes,
cosmetic content, social systems.

A P0 or P1 item cannot be closed by a documentation change alone unless
the original issue is documentation-only. Do not downgrade severity
merely because the fix is difficult.

------------------------------------------------------------------------

## 4. Phase 0 --- Re-baseline and repository governance

**Priority: P0. Complete before substantive implementation.**

### 4.1 Establish an auditable baseline

Tasks: 1. Record current commit, branch, worktree state and repository
version. 2. Identify all project scripts, scenes, resources, mission
data, test suites, scripts and CI files. 3. Identify the authoritative
test runner and exact invocation. 4. Run the full test suite once
without modifications. 5. Save raw output, exit code, duration and
environment information. 6. Record skipped tests, capped searches,
warnings and expected failures separately. 7. Verify that test counts in
summaries match actual discovered and executed test cases. 8. Record
whether Android SDK, JDK, Godot editor and export templates are
installed and their versions. 9. Record whether signing credentials are
available without printing or committing secrets. 10. Create a
machine-readable baseline report, preferably JSON, plus a readable
Markdown summary.

Acceptance: - Baseline commit and environment are recorded. - Test
output is retained. - Test counts reconcile exactly. - Skipped tests and
limitations are visible. - No repository state is changed by baseline
commands.

### 4.2 Establish one source of truth

`SSOT.md` must be the authoritative game-design and rule reference, not
a duplicate of every implementation detail.

Define ownership: - `SSOT.md`: game pillars, rules, state transitions,
canonical terminology and approved mechanics. - `DESIGN_SYSTEM.md`:
visual tokens, typography, spacing, component rules and accessibility
conventions. - `docs/GAME_RULES.md`: player-facing explanation of actual
rules. - `docs/missions/*.md`: mission intent, intended lessons,
challenge conditions and design review. - `docs/audit/*.md`: dated
evidence and audit findings. - `TEST_MATRIX.md`: test inventory and
command-to-suite mapping. - `RELEASE_READINESS.md`: current release gate
state. - `CHANGELOG.md`: shipped changes only. - `README.md`: current
product overview and developer setup. - `docs/STORE_LISTING.md`: store
copy and asset checklist.

Add a "last verified against commit" field to documents that contain
volatile implementation facts.

Acceptance: - Every volatile fact has one authoritative owner. -
Duplicated facts link to the owner or are generated. - Old documents are
marked historical, superseded or current. - No document states a
different orientation, mission count, version or SDK requirement from
source.

------------------------------------------------------------------------

## 5. Phase 1 --- Simulation and solver correctness

**Priority: P0. Preserve existing mechanics unless a defect is proven.**

### 5.1 State transition contract

Create or verify a formal transition contract for one simulation tick.

Document and test: - Player action validation and execution order. -
Player movement and interaction timing. - Guard perception and state
update order. - Camera perception and disable timing. - Noise generation
and investigation selection. - Door/key/keycard interactions. - Target
pickup and extraction. - Detection, capture and mission failure. -
Simultaneous events and tie-breaking. - Event emission order. - Tick
increment and terminal-state handling.

For every simultaneous event, specify deterministic ordering. Never rely
on Dictionary iteration order, node traversal order, frame timing or
incidental container order.

Acceptance: - One canonical tick-order document exists. - Every
order-sensitive rule has a deterministic test. - Repeated execution from
identical initial state and plan yields identical state and event log.

### 5.2 State-key completeness

Audit all solver and simulation state keys.

The state key must contain every variable that can alter future legal
actions, transitions, score or terminal result. It must exclude only
values proven irrelevant to future behaviour.

Test: - Same player location but different guard states. - Same visible
board but different hidden timers. - Different guard detours. -
Different investigation targets. - Different door/lock/key states. -
Different camera states. - Different noise events and their expiry. -
Different carried-object state. - Different action/tick budget. -
Different challenge-relevant flags. - Different mission-specific state.

Construct paired states that differ in exactly one field and prove
whether they must or must not have different keys.

Acceptance: - State-key field inventory is documented. - Every
future-affecting field has a regression test. - No state collision
changes solver result or mission outcome.

### 5.3 A\* and reference search

Verify: - Correct `g`, `h` and `f` handling. - Reopening a state when a
better path is found. - Goal handling only when optimality conditions
are satisfied. - Stable tie-breaking. - No mutable-state aliasing
between queued nodes. - Correct parent reconstruction. - Correct
no-solution vs search-limit vs invalid-input result. - Search cap is
explicit and surfaced to callers. - Heuristic admissibility/consistency
is proved or the solver does not claim optimality. -
Cancellation/timeout does not return a false "no solution".

Build a small independent reference BFS/Dijkstra oracle for bounded
state spaces. Differentially test generated cases with fixed seeds.

Do not compare A\* with an incomplete reference run and call it a pass.
A capped reference result must be `INCONCLUSIVE`, not PASS.

Required adversarial test classes: - Equal-cost alternatives. - A state
first reached by a longer route and later by a shorter route. -
Cycles. - Narrow corridors. - Doors and keys. - Multiple guards. -
Camera and guard overlap. - Noise interactions. - Mission-specific
objective flags. - Maximum action/tick budget. - Unreachable
extraction. - State-space cap reached.

Acceptance: - Every test outcome is PASS, FAIL or INCONCLUSIVE. -
Inconclusive cases are reported, not silently skipped. - Solver returns
an explicit result type with reason and metrics. - At least 100
deterministic generated seeds are run in CI where runtime permits;
larger nightly tests can run separately. - Every discovered bug has a
minimal regression case.

### 5.4 Deterministic replay

Verify: - Replay contains sufficient initial state and action/event
information to reproduce the exact run. - Replay version is explicit. -
Invalid or truncated replay data fails safely. - Seek reconstructs all
simulation state, event cursor, audio cursor and UI state. - Seeking
forward/backward repeatedly yields the same result as replaying from
tick zero. - Pause/resume and speed changes do not mutate simulation
outcomes. - Replays from old supported versions are either migrated or
clearly rejected. - A replay cannot silently display a different run.

Acceptance: - Determinism tests compare canonical state hashes at every
tick. - Seek-to-tick-N matches uninterrupted simulation at N. - Repeated
seek operations are idempotent. - Corrupt replay fixtures produce
controlled errors.

### 5.5 Guard and camera adversarial behaviour

Test all state transitions, including: - Patrol interruption. -
Suspicion escalation and decay. - Investigation target selection. -
Investigation completion. - Patrol resumption. - Multiple
disturbances. - Simultaneous player and noise stimuli. - Blocked
investigation paths. - Empty patrol routes and empty camera facing
definitions. - Guard overlap and collision. - Guard state after door/key
changes. - Detection boundaries and line-of-sight edge cases. - Camera
disable/enable timing. - Guard/camera detection on the same tick. -
Boundary cells and map corners. - Long-duration loops and timer expiry.

Potential enhancements such as hearing, radio alerts, search zones and
shared alert states are NOT automatically approved. First write a design
proposal, define deterministic transition semantics, prove solver
compatibility and add tests. Avoid adding complexity that makes the
system opaque.

Acceptance: - No crash or undefined behaviour on malformed but safely
loadable content. - Every guard state transition has tests. - All
perception boundaries have exact expected results. - No hidden
dependence on frame rate.

------------------------------------------------------------------------

## 6. Phase 2 --- Save, data integrity and recovery

**Priority: P0.**

### 6.1 Transactional save behaviour

Verify the full write protocol: 1. Serialize a complete new save to a
temporary file. 2. Flush and close the file. 3. Validate the temporary
file by reading and parsing it. 4. Preserve the last known-good save. 5.
Atomically promote the new save where supported. 6. Retain a recoverable
backup. 7. Never delete the only known-good copy before the replacement
is confirmed. 8. Report each failure with a structured result.

Test failures at every write/rename/flush/parse step.

### 6.2 Corruption recovery

Test: - Missing primary. - Missing backup. - Corrupt primary with valid
backup. - Valid primary with corrupt backup. - Both corrupt. - Empty
file. - Truncated file. - Invalid JSON. - Valid JSON with invalid
schema. - Permission denied. - Disk full. - Interrupted write. -
Temporary file left after process termination. - Recovery followed by
another save. - Recovery followed by app restart.

The known-good backup must not be overwritten by a corrupt primary or by
a failed recovery attempt.

### 6.3 Version migration and future versions

Test: - Every supported historical save version. - Missing optional
fields. - Unknown fields. - Invalid types. - Values outside range. -
Duplicate unlock/progress entries. - Future schema version.

A future-version save must be preserved without mutation. The app must
not load it as if it were a current save and then overwrite it.

### 6.4 Save user experience

-   Recovery warning must remain visible until the user has acknowledged
    it or the underlying issue is resolved.
-   Retry must be safe and idempotent.
-   Warning text must explain what happened and what the player can do.
-   Do not use technical stack traces in player-facing messages.
-   Do not claim progress was saved when the write failed.
-   Avoid blocking the main thread for large operations.

Acceptance: - Fault-injection tests cover each critical filesystem
boundary. - At least one known-good save survives every simulated
failure. - No save error is silently swallowed. - All save results are
structured and testable.

------------------------------------------------------------------------

## 7. Phase 3 --- Mission data, validation and content safety

**Priority: P0.**

### 7.1 Mission schema

Create a formal versioned schema and validator for every mission file.

Validate: - Required top-level keys. - Types and allowed values. -
Unique mission ID. - Chapter membership. - Map exists and is
rectangular. - Every tile glyph is known. - Exactly one player start. -
Required objective and extraction definitions. - Valid coordinates. -
Coordinates in bounds. - Walls and impassable cells are respected. -
Doors, locks and keys are internally consistent. - Guard patrol paths
are valid. - Guard start positions are valid. - Camera facing/range data
are valid. - Noise spots are valid or derived safely. - Tick/par limits
are sensible. - Challenge conditions are supported. - Prerequisites
reference existing mission IDs. - No unlock cycles. - No duplicate IDs
or duplicate challenge IDs. - All required assets exist. - Text fields
are non-empty and within layout limits.

Never rely on `assert()` for player-facing or external content
validation. Assertions may remain for internal programmer invariants,
but invalid mission data must produce a structured error.

### 7.2 Mission loading

-   Return a typed load result.
-   Include file path, mission ID and field path in developer
    diagnostics.
-   Provide a safe player-facing error screen.
-   Never crash because a mission file is missing or malformed.
-   Do not partially register a mission after validation failure.
-   Do not silently replace an invalid mission with a different mission.

### 7.3 Campaign graph

Verify: - Every mission is reachable through intended prerequisites. -
No mission is permanently locked due to a typo. - No chapter is
impossible to complete. - No cycle blocks progress. - Save migration
preserves unlocked and completed missions. - Replaying a mission does
not corrupt best result. - Completion and star updates are monotonic
unless an explicit reset is performed. - A reset clearly explains its
effect.

Acceptance: - All shipped missions pass the validator. - Deliberately
malformed fixtures fail with the expected error code. - Campaign graph
validation runs in CI. - Every mission has a validated solution and a
documented design intent.

------------------------------------------------------------------------

## 8. Phase 4 --- Gameplay quality and exploit audit

**Priority: P1. Design proposals must precede implementation.**

### 8.1 Exploit inventory

Create an exploit matrix. Test each exploit against current mechanics
and label it: - Intended strategy. - Harmless optimisation. - Balance
issue. - Rules bug. - Solver mismatch. - Content authoring issue.

At minimum examine: - Repeated distraction loops. - Guard investigation
reset loops. - Camera-disable timing. - Door/key bypasses. - Movement
through invalid or transitional cells. - Same-tick event ordering. -
Waiting to manipulate patrol phase. - Repeated undo/redo. - Action
deletion/reordering. - Plan execution after mission state changes. -
Duplicate actions. - Carrying target through blocked routes. -
Extraction without required objectives. - Challenge condition bypass. -
Star score farming. - Replay/score mismatch. - Mission restart/save
timing. - Any mismatch between preview and actual execution.

Do not remove clever solutions simply because they are unconventional. A
valid exploit is only a defect when it violates the intended rules or
damages the challenge.

### 8.2 Preview and execution parity

The planning preview must be derived from the same canonical rules as
execution.

Test: - Every action type. - Invalid action. - Conditional action. -
Interaction at boundaries. - Guard and camera transitions. - Detection
timing. - Target pickup and extraction. - Undo/redo. - Plan editing
after preview. - Mission restart. - Replay seek.

The preview must never display a safe outcome when execution produces a
different outcome under the same state and plan.

### 8.3 Meaningful decision audit

For each mechanic, document: - What decision does it create? - What
information does the player need? - What is the cost of choosing it? -
What alternatives exist? - How does the player learn its rules? - How
does it interact with other mechanics? - What prevents it from becoming
dominant or irrelevant?

If a mechanic creates no meaningful decision, simplify or remove it.

### 8.4 Difficulty and fairness

Do not use solver node count as the sole difficulty metric.

For each mission record: - Intended lesson. - Required knowledge. -
Optional advanced knowledge. - Intended solution(s). - Alternative valid
solutions. - Minimum action/tick count where known. - Solver search
complexity. - Risk of an unintuitive failure. - Clarity of available
information. - Whether failure is avoidable from information
presented. - Expected retry reason. - Challenge/star conditions.

No mission should require guessing about an undisclosed rule. Hidden
information may be part of the design, but the player must be told that
the information is unknown.

### 8.5 New gameplay ideas --- evaluate, do not automatically implement

Candidate mission archetypes: - Multiple objectives with trade-offs. -
Security systems with deterministic dependencies. - Timed extraction
windows. - Partial intelligence. - Decoy and distraction coordination. -
Alternative routes with different risks. - Limited-use equipment
choices. - Dynamic but deterministic mission phases. - Optional
objectives that alter score or unlocks.

Candidate systemic mechanics: - Security-zone alert states. -
Guard-to-guard communication. - Search areas. - Hearing/noise
propagation. - Security lockdown. - Environmental switches. -
Multi-stage objectives.

For each candidate, write a one-page proposal containing: 1.
Player-facing fantasy. 2. Exact rules. 3. New decisions created. 4.
Interaction with all existing systems. 5. State fields added. 6. Solver
implications. 7. UI and tutorial implications. 8. Mission content cost.
9. Exploit risks. 10. Automated tests. 11. Rejection criteria.

Do not add a candidate if it creates complexity without a clear player
benefit.

------------------------------------------------------------------------

## 9. Phase 5 --- Campaign, mission craft and replayability

**Priority: P1.**

### 9.1 Campaign target

Recommended full-release target: **25--30 high-quality missions**, not a
rushed 60-mission campaign.

The existing 12 missions should be reviewed first. Do not assume they
all meet the quality bar.

Every mission must: - Teach, test or combine a mechanic. - Have a
distinct tactical identity. - Be completable with the information
supplied. - Have a fair difficulty placement. - Have at least one
validated solution. - Have a clear failure explanation. - Have a
meaningful optional mastery objective where appropriate. - Fit the
campaign narrative/theme. - Be tested on the smallest supported screen.

### 9.2 Mission design template

Every mission design document must contain:

**Identity** - Mission ID and title. - Chapter. - Narrative premise. -
Mission objective. - Intended player experience.

**Teaching** - New mechanic or combination. - Required prior
knowledge. - Tutorial/instruction text. - What the player should
discover independently.

**Tactical design** - Map dimensions and topology. - Starting
information. - Hidden information. - Guards, cameras, doors, keys,
objectives and extraction. - Intended route(s). - Alternative
route(s). - Key decision points. - Main failure modes.

**Validation** - Solver result and version. - Reference search result or
explicit limitation. - Minimum known action count. - Tick/par budget
rationale. - Challenge validity. - Difficulty review. - Visual
legibility review. - Human playtest findings once available.

### 9.3 Campaign pacing

Design an intentional progression: - Early missions teach one rule at a
time. - Middle missions combine known rules. - Later missions require
planning across interacting systems. - Finale tests mastery rather than
introducing several unexplained mechanics. - Optional challenges extend
mastery without blocking ordinary completion.

Avoid introducing a new mechanic in the same mission that first demands
mastery of several previous mechanics.

### 9.4 Replayability

Prioritise: 1. Multiple valid approaches in authored missions. 2.
Meaningful challenge conditions. 3. Strong replay/debrief tools. 4.
Shareable replay/solution representation. 5. Curated challenge missions.

Evaluate daily/weekly challenges only after the campaign loop is strong.
If introduced, define content pipeline, fairness, reset time, offline
behaviour and anti-cheat expectations.

Mission editor and community sharing are post-launch candidates, not
launch blockers.

### 9.5 Mission acceptance gate

A mission cannot ship unless: - Schema passes. - Campaign graph
passes. - Solver finds a solution or an explicitly documented
human-designed exception is reviewed and independently validated. -
Reference validation is complete or its limitation is recorded. -
Preview and execution agree. - All challenge conditions are
achievable. - No unintended bypass exists. - UI is legible on 360 × 640
and 393 × 852. - Mission copy is clear. - At least one independent
reviewer can explain the objective and failure conditions.

------------------------------------------------------------------------

## 10. Phase 6 --- Onboarding and first-session experience

**Priority: P1. Must be tested with first-time players.**

### 10.1 First-session goals

A new player should understand: - What the objective is. - What the
player controls. - How to add and edit actions. - How guards and cameras
detect the player. - What happens when Execute is pressed. - How to
inspect failure. - How to retry.

Do not front-load every mechanic.

### 10.2 Tutorial design

Tutorials must: - Teach one concept at a time. - Use actual gameplay
rather than long text walls. - Allow the player to perform the action. -
Explain why an action is invalid. - Avoid blocking controls
unnecessarily. - Be skippable after the first exposure where safe. - Be
replayable from Help. - Save completion state robustly. - Work at small
screen sizes and larger text settings.

### 10.3 First-time-user test

Use participants who have not seen the game. Do not explain controls
before the session unless the tutorial itself provides that information.

Record: - Time to first meaningful action. - Time to first execution. -
Incorrect taps. - Misunderstood terms. - Requests for help. - First
failure cause. - Whether the player understands why failure occurred. -
Whether the player independently retries. - Whether the player can
explain the core loop in their own words.

Acceptance thresholds must be defined before the study, not after seeing
results. Suggested initial targets: - At least 80% can start and execute
the first mission without facilitator help. - At least 80% can identify
the cause of their first failure. - No critical tutorial blocker appears
in more than one participant. - Median first-mission completion time is
within the designed range.

These are internal study thresholds, not industry guarantees. If the
sample is small, report uncertainty and do not claim statistical
significance.

------------------------------------------------------------------------

## 11. Phase 7 --- Portrait UI/UX and visual design

**Priority: P1. Preserve the current design direction, improve
execution.**

### 11.1 Orientation and supported viewports

Portrait only. Required test viewports: - 360 × 640. - 360 × 800. - 393
× 852. - 432 × 960. - 800 × 1280 portrait tablet.

Also test actual devices with different density, aspect ratio, cutout
and navigation mode.

No landscape layout. No horizontal scrolling for primary game screens.

### 11.2 Safe areas and scaling

Verify: - Status bar and camera cutouts. - Gesture navigation bottom
inset. - Three-button navigation. - Dynamic system bars. - Keyboard
appearance where applicable. - Window resizing. - Font scaling. - Small
screen overflow. - Minimum touch targets. - Scroll reachability.

A screenshot that fits is not sufficient. Controls must be physically
comfortable to tap.

### 11.3 Planning board

This is the most important screen. Audit it separately.

Required: - Board remains readable at default zoom. - Player, guards,
cameras, doors, objectives and route are distinguishable without colour
alone. - Current tick and total tick budget are clear. - Selected action
is obvious. - Planned route and predicted movement are visually
distinct. - Detection warning names the source and consequence. -
Invalid action explains the exact reason. - Action list can be reviewed
and edited. - Undo/redo state is clear. - Execute is visually dominant
but cannot be triggered accidentally. - Zoom/pan controls do not cover
important board information. - Map interaction does not conflict with
scrolling or system gestures. - The legend is accessible and explains
every icon/state.

Do not solve board crowding by shrinking text or hit targets.

### 11.4 Screen-by-screen review

Review all actual screens: 1. Main menu. 2. Chapter selection. 3.
Mission selection. 4. Mission briefing. 5. Intelligence/equipment
selection. 6. Planning board. 7. Action list/timeline. 8. Execution. 9.
Pause state. 10. Event log. 11. Failure debrief. 12. Success debrief.
13. Challenges. 14. Settings. 15. Save recovery warning. 16. Future
save-version warning. 17. Error/empty states. 18. First-run/tutorial
states.

For each screen document: - Primary user goal. - Primary action. -
Secondary actions. - Information hierarchy. - Touch target dimensions. -
Empty/loading/error states. - Small viewport behaviour. - Accessibility
semantics. - Navigation/back behaviour.

### 11.5 Visual polish

Retain the established dark blueprint/noir palette and yellow
primary-action language unless an evidence-backed design review
recommends a change.

Improve: - Character and guard visual identity. - Environment detail and
material treatment. - Security-device illustrations. - Map tile
hierarchy. - Lighting and depth. - Animation timing and easing. - Icon
consistency. - Typography hierarchy. - State transitions. -
Success/failure feedback. - Chapter and mission art.

Avoid: - Decorative effects that reduce map clarity. - Excessive glow. -
Tiny labels. - Too many competing accent colours. - Overuse of rounded
cards. - Inconsistent icon styles. - Unnecessary animation during
tactical decision-making.

All visual assets must have confirmed usage rights and be listed in
`ASSETS.md`.

### 11.6 Motion and feedback

Animations must: - Never alter simulation timing. - Be interruptible
where appropriate. - Respect reduced-motion setting. - Avoid delaying
retry. - Have consistent durations. - Provide feedback for important
state changes. - Never obscure a critical event.

### 11.7 UI acceptance

-   All 18 screen states reviewed.
-   No clipped text or inaccessible controls on required viewports.
-   No horizontal overflow.
-   Touch targets meet the design-system minimum (48 dp target unless a
    documented platform exception applies).
-   Text remains legible at 1.3× and 1.5× system scaling where
    supported.
-   Safe-area tests pass on real devices.
-   Screenshot diffs are reviewed, not blindly accepted.
-   All screenshots are generated from the actual build and carry
    viewport/build metadata.

------------------------------------------------------------------------

## 12. Phase 8 --- Accessibility and localisation readiness

**Priority: P1.**

### 12.1 Accessibility

Audit: - TalkBack labels. - Semantic roles. - Focus order. - Focus
visibility. - Button names. - State announcements. - Colour-independent
state encoding. - Contrast. - Text scaling. - Reduced motion. -
Audio-only information. - Haptic-only information. - Touch target
size. - Timing-dependent interactions. - Error messages.

A game map may require custom accessibility semantics. Provide a
meaningful textual representation of the board and selected entity; do
not assume that the visual grid alone is accessible.

### 12.2 Colour

Test common colour-vision deficiencies. Player, guards, cameras and
security zones must use shape, icon, pattern or label in addition to
colour.

### 12.3 Localisation readiness

Even if the initial release is English-only: - Externalise player-facing
strings. - Avoid concatenating sentence fragments. - Support
pluralisation. - Avoid text embedded in images. - Test long strings. -
Keep terminology consistent. - Ensure fonts support required
characters. - Design layouts for text expansion.

Do not claim a language is supported until the complete game, store
listing and accessibility text are translated and reviewed.

------------------------------------------------------------------------

## 13. Phase 9 --- Audio, haptics and game feel

**Priority: P2, but required for premium polish.**

### 13.1 Audio review

Listen to every sound in context, not only in isolation.

Review: - UI navigation. - Action selection. - Invalid actions. -
Movement. - Guard detection. - Camera detection. - Investigation. -
Distraction. - Door/key interactions. - Target acquisition. -
Extraction. - Success. - Failure. - Chapter transitions.

Check: - Loudness consistency. - Clipping. - Frequency fatigue. -
Repetition. - Timing. - Spatial clarity. - Music/SFX balance. - Audio
ducking. - Headphone and phone speaker playback. - Mute and independent
volume settings. - Background/resume behaviour.

### 13.2 Audio implementation

-   Audio must not affect simulation.
-   Missing audio files must fail gracefully.
-   Audio settings persist correctly.
-   Repeated events must not create unbounded simultaneous voices.
-   Audio playback must stop or pause appropriately when app is
    backgrounded.
-   Reduced-motion/accessibility settings must not be conflated with
    audio settings.

### 13.3 Haptics

Use haptics sparingly for meaningful confirmations. Provide a toggle.
Test Android devices where haptic APIs differ. Never make haptics the
only feedback channel.

Acceptance: - All shipped sounds reviewed in context. - No clipping or
major loudness mismatch. - Settings work and persist. -
Background/resume behaviour is correct. - Haptics are optional and
non-essential.

------------------------------------------------------------------------

## 14. Phase 10 --- Performance, reliability and Android release

**Priority: P0/P1.**

### 14.1 Performance profiling

Profile actual builds on: - A low-end supported Android device. - A
mid-range Android device. - A high-end Android device.

Record model, Android version, refresh rate, RAM, build hash and test
scenario.

Measure: - Cold start. - Warm start. - Main menu idle. - Largest mission
load. - Planning interactions. - Long execution/replay. - Save/load. -
Memory after repeated mission restarts. - Frame-time distribution. -
CPU/GPU utilisation where available. - Battery/thermal behaviour.

Targets: - No sustained gameplay frame drops attributable to the game on
supported devices. - 95th percentile frame time within the target frame
budget under normal gameplay. - No unbounded memory growth over repeated
mission/replay cycles. - No main-thread filesystem stall that visibly
freezes controls. - Startup and mission-load targets defined from
measured device data.

Do not invent performance numbers. Record measured results.

### 14.2 Lifecycle and interruption

Test: - App backgrounded during planning. - App backgrounded during
execution. - Screen lock. - Incoming call/notification. - Process killed
by OS. - Low memory. - Rotation attempt. - App resumed after hours. -
Back button on every screen. - Repeated taps during transition. - Save
during interruption.

The app must never corrupt save or replay state when interrupted.

### 14.3 Android build reproducibility

Resolve the compile SDK/build-tools mismatch.

Create one documented, reproducible toolchain: - Godot version. - Export
template version. - JDK version. - Android SDK platform. - Build-tools
version. - Gradle/Android plugin versions if applicable. - NDK version
if applicable. - Target SDK. - Minimum SDK. - Signing method.

The build script and export preset must agree. Fail the build if they do
not.

### 14.4 Release artifact validation

For each release candidate: - Build AAB from a clean checkout. - Verify
package/application ID. - Verify version name and version code. - Verify
min/target/compile SDK from artifact metadata and build logs. - Verify
64-bit ABI support as required. - Verify app icon and launch screen. -
Verify signing certificate fingerprint without exposing private keys. -
Verify permissions are minimal and justified. - Verify no debug flags or
test-only menus. - Verify no development endpoints. - Verify no
accidental secrets. - Verify app size and asset inclusion. - Install
from the generated artifact or Play internal testing track. - Run the
full smoke test on installed build.

Do not commit signing keys, passwords, keystores or service credentials.
Use local secure configuration or CI secrets.

### 14.5 Privacy and Play policy

Review current Play Console declarations and applicable policies at
release time.

Verify: - Privacy policy is accurate and publicly accessible. - Data
Safety form matches actual SDKs and data flows. - No undeclared
analytics, crash reporting or advertising SDK. - Permissions are
justified. - No unnecessary account or personal data collection. -
Children/families classification is accurate. - Ads and monetisation
declarations match actual behaviour. - Content rating is accurate. -
Store listing does not claim unsupported features. - User data
deletion/support process exists if any user data is collected. -
Third-party SDK privacy disclosures are current.

A privacy document in the repository is not sufficient proof that Play
Console declarations are correct.

------------------------------------------------------------------------

## 15. Phase 11 --- Analytics and product measurement

**Priority: P2. Do not implement until privacy review and owner
approval.**

### 15.1 Minimum useful event model

If analytics are approved, collect only what is needed: - First
launch. - Tutorial start/complete/skip. - Mission start. - Mission
completion/failure. - Attempts per mission. - Hint usage. - Challenge
start/complete. - Session start/end. - Crash/ANR. - Settings changes
only where needed for usability research.

Do not collect precise location, contacts, unrelated identifiers or
sensitive personal data.

### 15.2 Product metrics

Measure: - First-session activation. - Tutorial completion. - First
mission completion. - Mission-by-mission funnel. - Retry rate. -
Abandonment. - Median attempts. - Hint usage. - Challenge
participation. - D1/D7/D30 retention when sample sizes support
interpretation. - Crash-free users. - ANR rate. - Review sentiment.

Do not use retention metrics to justify manipulative design. The aim is
to make a game players choose to return to.

### 15.3 Privacy requirements

-   Analytics must be optional or otherwise legally justified.
-   Document data collected, purpose, retention and deletion.
-   Avoid unnecessary persistent identifiers.
-   Do not add SDKs without owner approval.
-   Ensure offline play remains functional.
-   Do not block core gameplay on analytics network calls.

------------------------------------------------------------------------

## 16. Phase 12 --- Human playtesting

**Priority: P1. Start once a stable build is available; do not postpone
until every feature is complete.**

### 16.1 Study groups

Use separate groups: - First-time mobile puzzle players. - Experienced
tactical/puzzle players. - Players unfamiliar with the genre. -
Accessibility participants where feasible.

Do not use only the developer or people already briefed on the
mechanics.

### 16.2 Test protocol

For each session: 1. Give the participant the build without explaining
the rules. 2. Ask them to think aloud only if it does not distort the
task; also run silent observation sessions. 3. Record screen and
interaction with consent. 4. Observe first launch and tutorial. 5.
Observe first mission. 6. Observe a mission that combines mechanics. 7.
Observe a failure and retry. 8. Ask the player to explain what happened.
9. Ask what they found satisfying, confusing and frustrating. 10. Ask
whether they would voluntarily play another mission and why.

Do not lead the participant to the intended answer.

### 16.3 Record objective and subjective evidence separately

Objective: - Task completion. - Time. - Taps. - Mis-taps. -
Abandonment. - Retry. - Hint use. - Errors.

Subjective: - Clarity. - Fairness. - Tension. - Satisfaction. -
Perceived control. - Visual polish. - Desire to replay.

### 16.4 Playtest acceptance

Before each study, write hypotheses and success thresholds.

Do not claim statistical significance from a small convenience sample.
Report participant count, recruitment limitations and confidence.

Critical usability issues must be fixed and retested. A feature is not
accepted because one participant liked it.

------------------------------------------------------------------------

## 17. Phase 13 --- Store presence, launch and support

**Priority: P1 before public release.**

### 17.1 Store listing

Create a truthful listing: - Clear short description. - Strong first two
lines of full description. - Accurate screenshots from the release
build. - Feature graphic that communicates the unique planning
mechanic. - Icon legible at small size. - No misleading mockups. - No
unsupported claims about mission count, multiplayer, offline play or
features. - Consistent title, typography and visual identity.

### 17.2 Store conversion assets

Test whether screenshots communicate: 1. Plan your heist. 2. Outsmart
security. 3. Execute the plan. 4. Learn from failure. 5. Master
increasingly complex missions.

The first screenshot should explain the USP without requiring the user
to read a paragraph.

### 17.3 Launch stages

1.  Internal testing.
2.  Closed testing with target players.
3.  Fix critical issues.
4.  Open testing or staged rollout if appropriate.
5.  Monitor crashes, ANRs and reviews.
6.  Expand rollout only when stability criteria are met.

### 17.4 Support readiness

Provide: - Support contact. - Known-issues page. - Bug-report
instructions. - Version/build identification. - Privacy policy. - Data
deletion instructions if relevant. - Clear process for save corruption
reports. - Response plan for critical issues.

------------------------------------------------------------------------

## 18. Phase 14 --- Post-launch candidates (not launch blockers)

Evaluate only after the core product is stable: - Daily/weekly curated
challenge. - Shareable replay code. - Community mission sharing. -
Mission editor. - Additional chapters. - New security systems. -
Cosmetic customisation. - Leaderboards. - Cloud save. - Online co-op or
competitive modes.

For each feature, require a separate proposal with: - Player problem
solved. - Evidence of demand. - Scope. - Online/offline implications. -
Abuse and cheating model. - Privacy impact. - Maintenance cost. - Server
cost. - Accessibility impact. - Acceptance tests.

Do not add online multiplayer as a shortcut to replayability. It would
materially change architecture, security, moderation, support and
ongoing cost.

------------------------------------------------------------------------

## 19. Cross-cutting technical quality requirements

### 19.1 Error handling

-   No uncaught errors from user data, mission files or save files.
-   Errors include actionable developer context.
-   Player-facing messages are concise and non-technical.
-   No silent fallback that changes game rules.
-   All recoverable failures have an explicit recovery path.

### 19.2 Resource lifecycle

-   Release temporary resources.
-   Avoid signal connection duplication.
-   Avoid orphaned nodes and timers.
-   Stop audio/replay processing when screens are inactive.
-   Prevent repeated scene transitions.
-   Ensure restart does not accumulate stale state.

### 19.3 Input handling

-   Prevent double submission.
-   Debounce destructive actions where needed.
-   Undo/redo must have precise semantics.
-   Touch input must not conflict with map pan/zoom/scroll.
-   Back navigation must be consistent.
-   Destructive reset requires confirmation and clear consequence.

### 19.4 Security and integrity

-   No secrets in repository.
-   Validate all externally supplied data.
-   Do not trust replay/import data.
-   Bound file sizes and collection sizes.
-   Avoid unsafe deserialisation.
-   Avoid arbitrary path access from mission data.
-   Avoid executing content as code.
-   If sharing is added, validate imported content and impose resource
    limits.

### 19.5 Maintainability

-   Avoid giant UI scripts where responsibilities can be cleanly
    separated.
-   Keep simulation independent of UI nodes.
-   Use typed result objects for failure paths.
-   Keep mission data declarative.
-   Avoid duplicate rule implementations.
-   Add comments for non-obvious deterministic ordering and invariants.
-   Do not refactor working code without tests and a clear benefit.

------------------------------------------------------------------------

## 20. Required test strategy

### 20.1 Test layers

1.  Unit tests for pure rule functions.
2.  Simulation transition tests.
3.  Property-based/generated tests with fixed seeds.
4.  Differential solver tests.
5.  Mission schema and campaign graph tests.
6.  Save fault-injection tests.
7.  Replay determinism tests.
8.  UI interaction tests.
9.  Screenshot/layout tests.
10. Accessibility checks.
11. Performance profiling.
12. Android install/lifecycle tests.
13. Human playtests.
14. Store/release compliance review.

### 20.2 Test result rules

Every test run must report: - Passed. - Failed. - Skipped. -
Inconclusive. - Duration. - Environment. - Commit SHA. - Command.

Do not report only a single total count.

### 20.3 CI pipeline

Create or verify a CI workflow that: - Runs on pull requests and
main-branch pushes. - Imports/validates project resources. - Runs static
checks. - Runs the complete automated suite. - Validates all mission
content. - Checks docs/source version consistency. - Checks formatting
where configured. - Produces a machine-readable test report. - Fails on
test failure or invalid mission. - Does not require signing secrets for
ordinary test jobs.

A separate protected release workflow may build signed artifacts using
secure CI secrets.

### 20.4 Regression policy

Every bug fix must include: - A test that fails before the fix. - The
smallest reproduction. - A test that passes after the fix. -
Confirmation that relevant neighbouring behaviour still passes.

------------------------------------------------------------------------

## 21. Documentation reconciliation checklist

Audit and reconcile these exact files: - `README.md` - `SSOT.md` -
`DESIGN_SYSTEM.md` - `GAME_DESIGN_AUDIT.md` - `UI_UX_AUDIT.md` -
`IMPLEMENTATION_ROADMAP.md` - `PRE_PLAYTEST_READINESS_AUDIT.md` -
`PLAYER_STUDY.md` - `QUALITY_SCORECARD.md` - `KNOWN_ISSUES.md` -
`TEST_MATRIX.md` - `RELEASE_READINESS.md` - `CHANGELOG.md` -
`docs/GAME_RULES.md` - `docs/RELEASE_CHECKLIST.md` -
`docs/STORE_LISTING.md` - `docs/PRIVACY_POLICY.md` - `docs/audit/*.md` -
`docs/missions/*.md` - `ASSETS.md`

Specific reconciliation: 1. Portrait-only statement everywhere. 2.
Current mission count from actual registry. 3. Current version from
project metadata. 4. Test totals generated from the latest run. 5.
SDK/toolchain values from actual build configuration. 6. Current known
issues only in the active list. 7. Historical issues clearly labelled
resolved with commit and evidence. 8. No unsupported multiplayer,
online, analytics or monetisation claims. 9. Store copy exactly matches
shipped features. 10. Privacy copy exactly matches actual data flows.
11. Screenshots correspond to current build. 12. No old scorecard is
presented as current.

Do not delete historical reports. Move them to an archive folder or mark
them `HISTORICAL — NOT CURRENT` and link the new report.

------------------------------------------------------------------------

## 22. Master acceptance gates

A phase can be closed only when all relevant gates pass.

### Gate A --- Engineering

-   No known P0 simulation/save/schema defect.
-   Full automated suite passes.
-   No unexplained skips or inconclusive cases in critical coverage.
-   Solver differential evidence is recorded.
-   Replay determinism passes.
-   Mission validator passes all shipped missions.
-   CI is green.

### Gate B --- Gameplay

-   No known dominant exploit that invalidates intended challenge.
-   Preview and execution agree.
-   Mission objectives and failure conditions are understandable.
-   Campaign progression has no dead ends.
-   Difficulty is supported by playtest evidence, not solver complexity
    alone.

### Gate C --- UX

-   All core screens reviewed.
-   Required viewports pass.
-   Touch targets and safe areas pass on devices.
-   Tutorial is understood by first-time players.
-   Failure explanation supports successful retry.
-   Accessibility blockers are resolved or explicitly documented.

### Gate D --- Content

-   Full-release mission target is met.
-   Every mission has a design brief and validated solution.
-   Mission variety is demonstrated by mechanics and decision structure,
    not merely art/map changes.
-   Campaign pacing is reviewed.
-   Store mission count is accurate.

### Gate E --- Android

-   Reproducible release build.
-   Effective SDK values verified.
-   Signed AAB verified.
-   Real-device install and lifecycle tests pass.
-   Performance measured on named devices.
-   No critical crash/ANR.
-   Privacy and Play declarations verified.

### Gate F --- Player evidence

-   First-time onboarding study complete.
-   Core gameplay study complete.
-   Major usability issues fixed and retested.
-   Difficulty curve reviewed.
-   Player enjoyment and replay intent reported with sample limitations.
-   No unsupported claims of market success.

### Gate G --- Release

-   Store listing and assets final.
-   Privacy policy and Data Safety accurate.
-   Content rating and target audience accurate.
-   Support process exists.
-   Release candidate smoke-tested.
-   Rollback/staged rollout plan exists.
-   Known issues disclosed internally and, where appropriate, publicly.

------------------------------------------------------------------------

## 23. Scorecard rules

Score each category 0--10 with evidence and a confidence label.

### Engineering scorecard

-   Simulation correctness.
-   Solver correctness.
-   Save integrity.
-   Mission validation.
-   Replay determinism.
-   Input safety.
-   Performance.
-   Android reliability.
-   CI/reproducibility.
-   Documentation integrity.

### Product scorecard

-   Core-loop clarity.
-   Tactical depth.
-   Mission variety.
-   Campaign pacing.
-   Difficulty fairness.
-   Onboarding.
-   Replayability.
-   Visual presentation.
-   Audio/feedback.
-   Accessibility.

### Player scorecard

-   First-session comprehension.
-   Perceived fairness.
-   Satisfaction.
-   Desire to replay.
-   Perceived challenge.
-   Perceived polish.
-   Willingness to recommend.

Rules: - No 9+ score without explicit evidence. - No player-dependent
category can receive a final score before playtesting. - No performance
score without device measurements. - No audio score without listening
review. - Averages must not hide a critical weak category. - The release
gate is category-by-category, not average-only. - Report confidence:
High, Medium or Low.

------------------------------------------------------------------------

## 24. Execution order and dependency map

Use this order. Do not parallelise dependent work merely to appear
faster.

  ------------------------------------------------------------------------------
                  Order Phase                 Dependency       Output
  --------------------- --------------------- ---------------- -----------------
                      0 Re-baseline           None             Verified baseline
                                                               report

                      1 Documentation         0                Reconciled
                        governance                             source-of-truth
                                                               map

                      2 Simulation/solver     0                Correctness
                                                               evidence

                      3 Save/data integrity   0                Fault-injection
                                                               evidence

                      4 Mission validation    2, 3             Validated
                                                               campaign

                      5 Gameplay/exploit      2, 4             Approved
                        review                                 mechanics and
                                                               exploit matrix

                      6 Onboarding            5                First-session
                                                               build

                      7 UI/UX and             6                Portrait UX
                        accessibility                          candidate

                      8 Audio/game feel       7                Polished feedback
                                                               candidate

                      9 Performance/Android   2--8             Device-verified
                                                               release candidate

                     10 Human playtesting     6--9             Player evidence
                                                               report

                     11 Campaign              5, 10            Full-release
                        expansion/balance                      campaign

                     12 Analytics, if         Privacy review   Minimal
                        approved                               measurement plan

                     13 Store/release         9--12            Release candidate
                                                               and launch pack
  ------------------------------------------------------------------------------

Human playtesting must begin as soon as the stable first-session build
is ready. It does not need to wait for the entire final campaign.

------------------------------------------------------------------------

## 25. Claude Code implementation protocol

For each phase:

1.  State the phase objective.
2.  List exact files inspected.
3.  List exact findings confirmed.
4.  List findings already fixed or not applicable.
5.  Explain the proposed change and why it is necessary.
6.  Identify simulation/save/schema/UI/replay/mission dependencies.
7.  Identify risks and rollback strategy.
8.  Implement the smallest coherent change.
9.  Add regression tests before declaring completion.
10. Run focused tests.
11. Run full regression tests.
12. Run mission validation.
13. Run relevant static checks.
14. Inspect actual UI/screenshots if UI changed.
15. Update docs and scorecard with evidence.
16. Review `git diff` for unintended changes.
17. Report commit SHA and exact test output.

Do not silently continue into the next phase if a gate fails.

### Required completion report

For every phase return:

``` text
PHASE:
STATUS: PASS / FAIL / BLOCKED / INCONCLUSIVE

BASELINE COMMIT:
FINAL COMMIT:

FINDINGS CONFIRMED:
FINDINGS ALREADY RESOLVED:
FILES CHANGED:

IMPLEMENTATION:
TESTS ADDED:
TEST COMMANDS:
TEST RESULTS:
SKIPPED / INCONCLUSIVE TESTS:

MANUAL VERIFICATION:
DEVICE / ENVIRONMENT:

KNOWN LIMITATIONS:
REGRESSION RISKS:
DOCUMENTATION UPDATED:

ACCEPTANCE CRITERIA:
- [criterion]: PASS/FAIL with evidence

NEXT PHASE:
```

------------------------------------------------------------------------

## 26. Explicit non-goals for the immediate cycle

Do not implement these until the core game and release gates justify
them: - Online multiplayer. - Real-time PvP. - User accounts. - Cloud
save. - Mission editor. - User-generated content hosting. - Public
leaderboards. - Daily login streaks. - Loot boxes. - Energy systems. -
Forced ads. - Subscription gates. - Cosmetic shop. - Unnecessary
analytics SDKs. - Randomised guard behaviour that breaks determinism.

These may be evaluated later, but they are not substitutes for strong
core gameplay.

------------------------------------------------------------------------

## 27. Final definition of done

Perfect Heist is ready for a public launch candidate only when:

1.  The core deterministic simulation and solver have reproducible
    correctness evidence.
2.  Save and replay systems survive fault injection and interruption.
3.  Every shipped mission passes schema, campaign, solution and exploit
    checks.
4.  The campaign has 25--30 genuinely differentiated, quality-controlled
    missions, or the owner explicitly approves a smaller release scope
    based on player evidence.
5.  First-time players can understand the planning loop without
    facilitator assistance.
6.  Failure is understandable and retry is fast.
7.  Portrait UI is usable on the supported device matrix.
8.  Accessibility blockers are resolved or documented with an explicit
    limitation.
9.  Audio has been reviewed in context.
10. Performance has been measured on named physical Android devices.
11. Android build configuration is internally consistent and the signed
    AAB is verified.
12. CI and release builds are reproducible.
13. Privacy, content rating, target audience and Play Console
    declarations match the actual product.
14. Store assets accurately represent the release build.
15. All P0 and P1 issues are closed.
16. All remaining P2/P3 issues have explicit owner approval and
    documented rationale.
17. Engineering, player and live-product evidence are reported
    separately.
18. No unsupported 9+/10, retention, fun or commercial-success claim is
    made.

**The objective is not to maximise the number of features or the number
of tests. The objective is to make every part of the game reinforce the
same compelling promise: plan intelligently, outsmart security, execute
cleanly and feel rewarded for mastering the system.**
