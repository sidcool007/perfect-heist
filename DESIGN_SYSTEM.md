# Perfect Heist — Design System ("Blueprint noir", portrait)

> **Last verified against commit `2657496` (0.11.0).** Tokens live in `src/ui/style.gd`; icons and sprites in `src/ui/art.gd`; screens in `src/ui/*.gd`.

Portrait-only, 393 dp baseline (phones keep a 393 dp wide layout, tablets expand). Everything is vector/procedural: no bitmap art to license.

## Principles
1. **One primary action per screen**, always the yellow key (CONTINUE / NEW GAME, PLAN HEIST, EXECUTE, NEXT MISSION, RETRY).
2. **Colour has a job and is never alone.** Player = cyan, guards = red, cameras = blue, target/selection/CTA = yellow, exit/success = green, suspicion/warning = amber. Every state also has a shape, icon or word (`!`/`?` badges, hatched cones, G1/C1 letter markers when enabled, tick/cross icons).
3. **Show consequences**: live route projection, red catch marker, plain-language debrief with a suggestion.
4. **Motion is minimal and optional**: press squish, short fades, guard gliding; all off under Reduce motion. No decorative animation during planning.
5. **Touch first**: 48 dp minimum (primary controls 52–56), enforced by the layout audit over six portrait configs (`ui_suite`).

## Tokens (`style.gd`)
| Token | Value | Use |
|---|---|---|
| INK / INK_2 | `#06111d` / `#08182a` | background / map inset |
| PANEL / PANEL_2 | `#0b1b2a` / `#10263a` | cards / raised controls |
| LINE | `#29445a` | borders |
| CYAN | `#27c8f4` | player, planned route, links |
| AMBER (yellow) | `#ffd21f` | primary action, target, selection |
| RED / BLUE | `#ff4d55` / `#35a9ff` | guards / cameras (and their vision) |
| GREEN / WARN | `#48d66b` / `#ffaa35` | exit, success / suspicion, caution |
| TEXT / TEXT_DIM | `#f4f7fa` / `#a9bac8` | primary / secondary text |
Radii: buttons 10, cards 14. Spacing grid 8. Contrast of text/graphic pairs is computed in `accessibility_suite`.

## Type (SIL OFL 1.1, bundled in `assets/fonts/`)
**Barlow** (Medium, SemiBold) is the one UI family. **Bebas Neue** is used only for the logo wordmark. Body 14–16 sp, secondary ≥ 12 sp.

## Components (theme type variations)
`Button` · `Primary` (yellow) · `Tool` / `ToolOn` (dock, icon + label) · `Ghost` · `Danger` · `Tab` / `TabOn` · `Card` / `CardSel` (yellow outline = selected) · sliders (32 px thumb) · toggles (28 px).

## Screens
Main menu · Campaign (chapters) · Mission list · Briefing (BRIEFING / INTEL / CHALLENGES) · Planning board (header, map with zoom/Reset View, status strip, timeline, contextual dock, plan strip, EXECUTE) · Action list · Replay (step, play/pause, 1×/2×/4×, seek, filters) · Event log · Failure / Success debrief · Challenges · Settings (Gameplay, Display, Audio, Accessibility, Data & Save, About) · save-recovery / future-version / failed-save banners. Screenshots: `docs/screenshots/portrait/`.
