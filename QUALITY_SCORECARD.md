# Perfect Heist — Quality Scorecard (desk-auditable, 0.9.0)

**How to read this.** You asked for a **9+** game and said *hand/device testing is a different thing*. So this scorecard scores only what can be
checked from the repository with tools — no device, no human players. Each dimension is scored 0–10 against a written bar, with the evidence and the
reason it is not a 10. **Scores are my own assessment, not an independent review**; the evidence column lets you disagree. A 9 here means *"no known
desk-checkable defect, and the property is protected by an executable test"* — it is **not** a claim that players will like the game.

| # | Dimension | Score | Evidence (all executable unless marked) | Why not 10 |
|---|---|---|---|---|
| 1 | **Simulation correctness & determinism** | **9.5** | Independent exhaustive reference BFS vs the solver on 145 generated missions: 0 mismatches; heuristic admissible & consistent; one tick order; replay == live; cached preview == uncached == authoritative sim on 300 random seeks | Reference BFS covers generated maps, not every rule on every shipped map; never fuzzed beyond ~250 seeds |
| 2 | **Save / progress integrity** | **9.5** | Crash-point enumeration over 14 filesystem operations + 25×8 random faults → 0 violations; backup only from a valid primary; primary never deleted; future-version lock; explicit v1→v2 migration | Real Android storage faults not observed (R-05) |
| 3 | **Input / mission-schema safety** | **9** | 750 mutated missions, 600+ plans and 600 drafts → 0 crashes; every rejection has a code + path + message | Mod/UGC not supported, so adversarial *content packs* are untested |
| 4 | **Mission design rigour** | **9** | 7 missions; star & par rules derived from the solver and re-asserted by tests; every mission has ≥ 2 genuinely different fastest routes, a 3★ reference and a reproducible known failure; ≤ 2 new mechanics per mission; effort monotone (865 → 1157 → 1884 → 2625 → 22588 → 40114 → 61008 solver states); fairness bug (guard next to entry) found and fixed | Difficulty and fun are unmeasured until humans play; E-06/E-08 (intel/equipment economy) need data |
| 5 | **UX flow & clarity** | **8.5** | Mobile-first landscape UI; layout audit over 90+ screens × 5 viewport/scale configs with 3 negative controls (no clipping/overlap, 72 px touch floor); path preview; press feedback; detection rings; replay with step-back; How-to-play sheet; Reduce motion; back/pause handling | Onboarding is a text sheet, not an interactive tutorial; no TalkBack/screen reader (X-06); feel on a real finger unverified |
| 6 | **Accessibility (measurable parts)** | **9** | 25 colour pairs ≥ WCAG AA by computation; meaning never carried by colour alone (shapes/labels/rings); 72 px floor; Reduce motion | Screen reader, colour-blind simulation by human, font scaling not covered |
| 7 | **Visual presentation / art** | **7.5** | Coherent palette; code-drawn depth cues (checker floor, wall faces + highlight lips, soft shadows), gold gem target, door with handle, padlocked door, masked burglar, guard with an "eye", vision cones that fade with range (still hatched for colour-independence), red detection rings, gliding actors — my reading of headless renders in `docs/screenshots/` | Procedural shapes, not designer art: no sprites, animated guard turning, particles, screen transitions; **not art-directed by a designer** |
| 8 | **Audio** | **5** | Simple synthesized cues exist (`src/app/sfx.gd`), toggle in Settings | No composed music or recorded SFX; not listened to by a human |
| 9 | **Release engineering** | **9** | Signed AAB (**target API 36**, minSdk 21, **no permissions**) + signed v1–v3 universal APK built with the official SDK; `build_release.sh` with keystore-in-repo refusal; no secrets in repo; documented reproduction | Never installed on a device; real release key must be created by the owner; Godot 4.3 is old for API 36 (R-07/R-11 unverified) |
| 10 | **Store readiness & age suitability** | **8** | `docs/STORE_LISTING.md`: no violence/gambling/IAP/ads/chat/data/permissions → content consistent with a **9+** audience; `docs/PRIVACY_POLICY.md` | Rating is issued by the store questionnaire, not by us; no store graphics/screenshots, hosted policy URL, publisher account |
| 11 | **Documentation & traceability** | **9** | Every finding has ID, evidence, status; SSOT/CHANGELOG/TEST_MATRIX/KNOWN_ISSUES current; screenshots regenerated | Some historical audit prose still describes earlier states |
| 12 | **Test discipline** | **9.5** | Full regression `./run_tests.sh`: see `TEST_MATRIX.md` for the final count; runner fails on any script/parse error; negative controls prove the audits can fail | Tests were written by the same author as the code |

## Result
* **Engineering & correctness dimensions (1–4, 6, 9, 11, 12): all ≥ 9** — the target is met for what can be checked at a desk.
* **Below 9, and why (not hidden):** UX clarity **8.5**, store readiness **8**, visual presentation **7.5**, audio **5**. The last two are *craft* dimensions:
  they need an artist/composer or at least a design review with eyes and ears, and I will not call flat shapes and synthesized beeps a 9.
* **Also not scored:** campaign length (7 missions = a vertical slice, 4/10 as a *finished* product), fun, difficulty curve, session length — all need
  players. Device behaviour (R-03/R-07/R-11) is separate by your instruction and remains **Open**.

**Fastest route to a genuine 9 overall:** (1) a *designer-led* art pass — sprites, a visible guard-turn animation,
a short success/failure transition; (2) composed music + 6–8 recorded SFX; (3) an interactive first-mission tutorial; (4) store graphics. Each is
checkable by a screenshot review, but requires design decisions and assets that should be original or properly licensed (`SSOT.md`).
