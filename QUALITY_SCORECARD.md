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
| 5 | **UX flow & clarity** | **9** | Mobile-first landscape UI; layout audit over 90+ screens × 5 viewport/scale configs with 3 negative controls; path preview; press feedback; detection rings; replay with step-back; How-to-play sheet; **interactive 5-step first-mission tutorial** (17 tests); **live route projection while planning** (proven equal to EXECUTE on every mission); plain-language debrief; opt-in tiered hints (`PLAYER_STUDY.md`); Reduce motion; back/pause handling | No TalkBack/screen reader (X-06); whether the tutorial/hints/projection work for real people is unverified (bots and my own walk-through only) |
| 6 | **Accessibility (measurable parts)** | **9** | 25 colour pairs ≥ WCAG AA by computation; meaning never carried by colour alone (shapes/labels/rings); 72 px floor; Reduce motion | Screen reader, colour-blind simulation by human, font scaling not covered |
| 7 | **Visual presentation / art** | **8** | Coherent palette; code-drawn depth cues (checker floor, wall faces, shadows), gem target, door/padlock icons, masked burglar, guard "eye", range-fading cones (still hatched), red detection rings, **guards turn smoothly, green/red end-of-run wash**, original store graphics — my reading of renders in `docs/screenshots/` and `docs/store/` | Procedural shapes, not designer-made sprites; no particles or screen transitions beyond the wash; **not art-directed by a designer** |
| 8 | **Audio** | **6.5** | Original synthesis engine; 7 designed effects; an 8-bar composed loop (A minor, 96 BPM: bass, pad, pluck melody, hats), background-thread render, Music toggle, pauses with the app; 36 checks (deterministic, loop seam silent, never clips, every bar audible) | **Nobody has listened to it** — tests prove technical sanity, not musicality; one loop only; no mixing/ducking against effects by ear |
| 9 | **Release engineering** | **9** | Signed AAB (**target API 36**, minSdk 21, **no permissions**) + signed v1–v3 universal APK built with the official SDK; `build_release.sh` with keystore-in-repo refusal; no secrets in repo; documented reproduction | Never installed on a device; real release key must be created by the owner; Godot 4.3 is old for API 36 (R-07/R-11 unverified) |
| 10 | **Store readiness & age suitability** | **8.5** | `docs/STORE_LISTING.md` (content consistent with 9+), `docs/PRIVACY_POLICY.md`, **icon, feature graphic and five 1920×1080 screenshots in `docs/store/`** | Rating is issued by the store questionnaire; no promo video, tablet screenshots, hosted policy URL or publisher account |
| 11 | **Documentation & traceability** | **9** | Every finding has ID, evidence, status; SSOT/CHANGELOG/TEST_MATRIX/KNOWN_ISSUES current; screenshots regenerated | Some historical audit prose still describes earlier states |
| 12 | **Test discipline** | **9.5** | Full regression `./run_tests.sh`: see `TEST_MATRIX.md` for the final count; runner fails on any script/parse error; negative controls prove the audits can fail | Tests were written by the same author as the code |

## Result
* **Engineering & correctness (1–4, 6, 9, 11, 12): all ≥ 9** — met for what can be checked at a desk.
* **UX clarity now 9.** **Below 9, and why (not hidden):** store readiness **8.5**, visual presentation **8**, audio **6.5**.
* **Not 9 in *all* aspects, and I will not pretend otherwise:** audio cannot be judged without ears, art without a designer's eye, and **campaign length is the
  biggest gap — 7 missions is a vertical slice (≈ 4/10 as a finished product; a 9 needs on the order of 25–40 curated missions, a difficulty curve measured on
  players, and more mechanics)**. Fun, difficulty and session length are unmeasurable without players. Device behaviour (R-03/R-07/R-11) is separate and **Open**.

**What would close the remaining gaps:** (1) someone listening to the music/SFX and adjusting by ear; (2) a designer-led sprite/animation pass; (3) 20+ more
missions, authored with `tools/try_mission.gd` and the existing solver-derived star rules (each mission is cheap to *validate*, expensive to *design well*);
(4) player data to tune the intel/equipment economy and the difficulty curve; (5) a device run.
