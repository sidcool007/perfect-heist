# Perfect Heist — UI/UX Audit (reliability, visual design, accessibility, touch)

> **STATUS: HISTORICAL — NOT CURRENT.** Snapshot of the landscape UI (0.9.0–0.10.0, 72–80 px targets). The portrait UI replaced it in 0.11.0. Kept as dated evidence; do not treat its scores, counts or facts as the current state. Current state: `docs/audit/05_ui_ux_portrait.md`, `DESIGN_SYSTEM.md`.

**Evidence classes used below** — **[T]** automated test that was run · **[M]** measurement that was run · **[E]** author's visual review of rendered
screenshots (not a designer, not users) · **[C]** code reading · **[–]** not verified. Nothing here was run on an Android device.

## 1. Reliability and performance (Workstream D)

Common files: `src/ui/main.gd`, `src/ui/board.gd`, `src/app/preview.gd` · tests `tests/suites/ui_suite.gd` (35), `board_suite.gd` (21), `save_suite.gd` (UI part).

| ID | Sev | Finding | Evidence | Fix | Regression test | Status |
|---|---|---|---|---|---|---|
| D-01 | P1 | Sheet content could clip on short viewports; long pages (debrief, settings) had no scrolling and could push actions out of reach | [C] fixed-size pages | Each page = scrolling content + **pinned footer** (Start / Investigate / Replay / Next …); briefing and debrief text scroll | layout audit: 0 problems over 85 screens | **Fixed [T]** (pre-fix behaviour not measured) |
| D-02 | P1 | Settings slider and every plan edit wrote to disk immediately | [C] `_store_settings`/`_refresh_plan` called `save()` | 0.7 s debounce; live visual/audio effect kept; results, back, pause, Retry flush at once | "30 plan edits + 30 slider events → 0 filesystem operations" | **Fixed [T]** |
| D-03 | P1 | Preview recomputed from tick 0 on every slider event (and rebuilt patrol paths each time) | [M] tick 90 on m3: **0.649 ms uncached vs 0.004 ms cached per read (≈185×)**, desktop CPU | Cached snapshots per mission; copy-on-read | cached == uncached; preview == authoritative `Simulation` for every guard/camera field at every tick 0–120 (4 real + 20 generated missions); mutation of a returned snapshot cannot corrupt the cache; changed mission data gets a new key | **Fixed [T]** (mobile timing [–]) |
| D-04 | P2 | Replay playhead moved in three places; a backward jump left the audio event pointer stale | [C] `_advance_to`, `_jump_to_event`, `_step_once` each set `next_event` differently | single `seek(t, audible)`; `next_event == events_behind(playhead)` always; backward/jump silent, forward audible | 300-seek random walk: pointer always equals playhead and sound count equals forward crossings; step-back / clamp / finish-once / jump-to-moment | **Fixed [T]** |
| D-05 | P1 | Critical warnings shared the auto-dismissing toast | [C] | separate persistent save banner (see A-06); toast timeout cannot hide it | UI test + layout audit "plan+banner+toast" | **Fixed [T]** |
| D-06 | P2 | UI assumed every mission loads | [C] | menu shows "mission unavailable: reason"; `load_mission` returns to menu with a message | `ui_suite`/`schema_suite` missing-mission test | **Fixed [T]** |
| D-07 | P1 | **Regression found by the audit:** after restyling buttons (more padding) the EXECUTE button overflowed the right edge by 2 px at 853 px logical width (4:3 tablet at max UI scale) | layout audit failed in the **integrated** run (the standalone UI run before the restyle had passed) | mission title ellipsizes (`clip_text`) instead of widening the bar | layout audit | **Fixed [T]** |
| D-08 | **P1** | **Board cells far too small to tap precisely**, and the "Interface size 1.5" setting made it worse (the bars take 270 of 480 logical px) | [M] below | **Pinch / wheel zoom (1–3×) and drag-pan** with clamping; tap-vs-drag slop; pinch never taps; zoom resets per mission; zoom hint in the briefing | `board_suite` (21): hit-testing at every cell, anchor stability, caps, clamp, tap/wobble/drag, pinch in/out, and an integration test (zoomed tap → planner gets exactly that cell; panning adds no step) | **Fixed [T]** (gesture feel on glass [–]) |
| D-09 | P2 | Replay could not step backwards | [C] | "< Back" / "Step >" | seek tests | **Fixed [T]** |
| D-10 | P3 | Engine prints "ObjectDB instances leaked at exit" at the end of the headless run | [M] warning only | none (test nodes are alive at `quit`); not an `ERROR:` so it does not fail the run | – | **Accepted** |

### Layout audit (what it checks and how it was validated)
For each of 5 viewport/scale configurations — logical **853×480** (1280×720 phone at max UI scale: the tightest case), **1280×720**, **1066×480**
(20:9 at max scale), **853×640** (4:3 tablet at max scale), 1280×720 (from 960×540) — and for the menu, both plan screens (with camera / intel /
noisemaker), every sheet page, the run bar, both result sheets, result mode and plan+banner+toast, it asserts for every *tappable* control:
inside the viewport; no overlap with another control; width and height ≥ 56 logical px; button text fits. When a sheet is open only the sheet and the
banner are audited (the sheet blocks input to everything beneath it, also tested).
**Validation of the audit itself:** three negative controls (an oversized, an overlapping and a 20 px control are injected and *must* be reported),
and it **did** catch D-07 in the integrated run. **Limits:** headless layout uses the real fonts and containers but not a real GPU/driver; it does
not see text rendered differently on a device; the 56 px floor is a *logical* number (see §3).

## 2. Visual design review **[E]** (rendered at 2400×1080, 1920×1080, 1280×720, 1600×1200, 960×540)

| ID | Sev | Observation | Status |
|---|---|---|---|
| V-01 | P2 | **Map readability:** cells are two flat tones; entry/exit/target/keycard/panel/door are **text labels** (IN, EXIT, $, KEY, P, L) and generic shapes (guard = triangle along its facing, camera = square with a line, player = disc). Readable and not colour-only, but there is no iconography or art direction; labels are small relative to a 46–59 px cell at zoom 1. | Open (art pass) |
| V-02 | P2 | **Animation / failure legibility:** playback jumped actors cell-to-cell and nothing marked the moment of detection. | **Fixed [T]**: actors glide between ticks during continuous playback (steps/jumps snap), a **Reduce motion** setting disables gliding, and the detection/contact tick draws red rings on the player and the detecting guard/camera joined by a line (`board_suite`, `ui_suite`). Feel on a device [–]. |
| V-03 | P3 | **Typography:** one family (Godot's bundled Open Sans), sizes 26/32/36 from one theme; hierarchy (title → body → dim) is clear. No custom type. | Accepted |
| V-04 | P2 | **Hierarchy:** the primary action (EXECUTE) looked identical to every other button. | **Fixed [T]**: accent button, contrast measured (5.10:1 normal, 6.83:1 hover/pressed; the first hover colour I picked measured 3.63:1 and was darkened) |
| V-05 | P2 | **Consistency:** menu, toolbar, sheets and slider used mismatched default styles on a mid-grey background. | **Fixed**: one explicit palette (`C_*` constants), unified button/panel/slider styles, dark identity background |
| V-06 | P3 | Toast messages overlapped the top rows of the map. | **Fixed [T]**: the toast sits above the bottom bar (tested not to overlay the map's top) |
| V-07 | P3 | No feedback on press. | **Partly fixed [T]**: the pressed cell highlights instantly and clears on release or when the touch becomes a drag. **Path preview built [T]**: pressing a cell shows the route a tap would add (blue line) or a red cross + reason if it would be refused; nothing changes until release (`ui_suite`: preview never mutates the plan). |
| V-08 | P2 | **Onboarding / legibility of symbols:** nothing explained IN/EXIT/$/KEY/L/D/P/C/?, the guard triangle, ! and ?, stars or zoom. | **Fixed [T]**: "How to play" sheet from the menu (goal, planning, symbols, guards, stars, map controls, failure) + learning outcome on each briefing and menu card; the sheet is in the layout audit. Comprehension [–] (needs players). |
| V-09 | P3 | Menu showed no overall progress. | **Fixed [T]**: "Stars: x / 21", per-mission outcome line. |

## 3. Touch ergonomics **[M]**

Physical sizes use **assumed** phone widths (6.7″ 20:9 ≈ 155 mm, 5.5″ 16:9 ≈ 122 mm, 8″ tablet ≈ 172 mm) because no device was available. Treat
absolute millimetres as ±15 %.

| config (logical) | mm/px | button 72 px | board cell at zoom 1 (m1 / m2 / m3 / m4) |
|---|---|---|---|
| 6.7″ 20:9, scale 1.0 (1600×720) | 0.097 | **7.0 mm** | 4.5 / 5.0 / 5.7 / 5.7 mm |
| 6.7″ 20:9, **scale 1.5** (1066×480) | 0.145 | 10.5 mm | **2.8 / 3.2 / 3.6 / 3.6 mm** |
| 5.5″ 16:9, scale 1.0 (1280×720) | 0.095 | 6.9 mm | 4.4 / 5.0 / 5.3 / 5.6 mm |
| 5.5″ 16:9, **scale 1.5** (853×480) | 0.143 | 10.3 mm | **2.7 / 3.1 / 3.6 / 3.6 mm** |
| 8″ tablet, scale 1.0 (1280×960) | 0.134 | 9.7 mm | 9.8 / 7.5 / 7.5 / 8.2 mm |

* **Buttons** were 72 px = 6.9–7.0 mm on phones at scale 1.0, slightly under the usual 7.6 mm / 48 dp guidance (X-05). They are now **80 px (≈ 7.7–7.8 mm)** and
  the audit floor is 72 px. Measure on a device to confirm.
* **Board cells** were the real problem (3–6 mm) → D-08. With 2.4× zoom a 5 mm cell becomes 12 mm, so precise taps are possible at every UI scale.
* At the maximum UI scale the toolbar still scrolls horizontally; the slider thumb is 56 px (≈ 5.4–8 mm).

## 4. Accessibility (desk audit)

Files `tests/suites/accessibility_suite.gd` (16). **Not** a substitute for testing with assistive technology or colour-vision-deficient players.

| ID | Sev | Finding | Evidence | Status |
|---|---|---|---|---|
| X-01 | P1 | **Contrast.** The old menu status text (#99aabb on Godot's default #4d4d4d background) measured **3.55:1 (fails AA 4.5)**; locked-mission text was dim. | [M] WCAG relative-luminance maths, validated against 21:1 (white/black), 4.48:1 (#777/white) and a negative control | **Fixed [T]**: all 25 text/graphic pairs now meet their minimum (lowest: door outline 3.12:1 vs 3.0; camera glyph 5.45:1; suspicion pip 4.63:1; text pairs 6.7–15:1) |
| X-02 | P1 | **Colour independence of security information.** | [C] guards = triangle along facing; vision = tint **plus diagonal hatch**; alertness = `!`/`?` glyphs; suspicion = segmented pip meter; cameras `C`, unknown `?`; panels/keys/exit/entry text-labelled; stars `[*]`/`[ ]` text; criteria `[OK]`/`[--]` | **Verified by source inspection [T-string checks]**. **No colour-vision simulation was run [–]** |
| X-03 | P2 | **Audio independence.** | every event that makes a sound also appears as text in the debrief's key-moment list (0 missing over 3 missions, ≥4 event types); sound off plays nothing | **Verified [T]** |
| X-04 | P2 | **Text scaling.** | UI scale 0.8–1.5, base 26 px; layout audited at 1.0 and 1.5; board shrink at 1.5 solved by zoom (D-08) | **Verified [T]** |
| X-05 | P2 | Touch targets borderline physically (§3) | [M] | **Mitigated [T]**: buttons raised 72 → 80 px (≈ 7.8 mm on the assumed 6.7″ phone vs the 7.6 mm / 48 dp guidance); the layout audit floor is now 72 px. Real millimetres still need a device [–]. |
| X-06 | P2 | **Screen readers (TalkBack), focus order, switch access** not addressed or tested; Godot 4.3's Android accessibility support is limited. | [–] | Open / not evaluated |
| X-07 | P3 | No reduced-motion setting (there is little motion today; add with V-02). | [C] | Open |

## 5. What was *not* audited
Real-device rendering, font fallback on OEM skins, gesture feel (pinch smoothness, accidental taps), one-handed reach, glare/outdoor contrast, haptics,
language/localisation, cognitive load and comprehension (does a new player understand the vision cone? is the debrief enough?). These need users.


## Addendum — 0.10.0 overhaul (the owner judged the UI "not at all appealing")
The previous UI was functional but had no identity (flat grey rectangles, system font, text-only mission list, no reward moments). It was rebuilt as "Blueprint noir"
(see `DESIGN_SYSTEM.md`). Evidence: renders in `docs/screenshots/` and `docs/store/`; `design_suite` (44), `ui_suite` (62: 155-screen layout audit incl. the new screens),
`accessibility_suite` (37 contrast pairs). **Limits:** appeal is a judgement, verified only by my own review of renders; no real players, no device, no designer.
New defects found and fixed while building it: route drawn as straight lines through walls; coaching/route-chip text overlap; result sheet overflow on short screens;
"camera camera" wording; legacy tests pinned to the old menu.
