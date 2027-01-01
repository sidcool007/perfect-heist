# Perfect Heist — Player Study (desk study: simulated players + newcomer walk-through)

> **STATUS: HISTORICAL — NOT CURRENT.** Desk study with simulated players on the seven-mission landscape build. It is not human playtest evidence. Kept as dated evidence; do not treat its scores, counts or facts as the current state. Current state: `KNOWN_ISSUES.md` and the (not yet run) human playtest phase.

**What this is, and is not.** I played the game *as a newcomer would* (driving the real UI and reading real renders), and wrote **simulated players** that use the
authoritative rules. That finds friction, spoilers, unclear wording and structural difficulty problems. It is **not a substitute for human playtesting**: a bot
cannot tell whether the game is fun, and my own reading of screenshots is one opinion. Nothing here is a measurement of real players.

## 1. Method
1. **Newcomer walk-through** of mission 1 and the debrief at 1920×1080 (renders in `docs/screenshots/`), reading every string as someone who has never seen the game.
2. **Bots** (`tools/player_bots.gd`): a *rusher* (straight key → target → exit, one try) and a *tweaker* (same route; after each failure it tries inserting waits at every
   point and keeps the variant that survives longest). Neither uses camera panels, noisemakers or intel, so they measure what timing alone can achieve.
3. **Background reading** (web search, 2027-01-01; blog/forum-grade sources, not research papers): see §4.

## 2. Bot results (real rules, deterministic)
| mission | rusher | tweaker: attempts to clear | stars from timing alone |
|---|---|---|---|
| m1 The Gallery | detected at step 10 | 45 | 1 |
| m1b The Archive | detected at step 31 | 29 | **3** |
| m2 Back Office | detected at step 14 | 61 | 1 |
| m4 Loading Dock | detected at step 14 | 73 | 1 |
| m3 The Vault | detected at step 10 | **not cleared** | – |
| m5 The Penthouse | detected at step 8 | **not cleared** | – |
| m6 The Server Farm | detected at step 10 | **not cleared** | – |

**Reading:** every mission defeats the naive rush (good: no free wins). Timing alone clears the first four (with the blunt bot needing dozens of tries; a human reasons
and will need far fewer) but **cannot** clear the last three, so panels, noisemaker and intel are genuinely required there: the intended teaching arc, confirmed
mechanically. m1b is the one mission where pure timing reaches 3★: reasonable for a second mission. *Caveat:* a hill-climbing bot is weaker than a thoughtful human, so
"not cleared" means "needs tools or insight", not "impossible".

## 3. Findings from playing it, and what changed
| # | Finding (as a player) | Fix | Test |
|---|---|---|---|
| P-01 | **The briefing spoiled the solution** ("a second panel sits in the key room…") before the player tried anything. | Briefing = story + lesson + stars. Hints are **opt-in, tiered**: first tap = one-sentence nudge; second tap = full hint. After two failures the debrief points to them. | `player_experience_suite` |
| P-02 | Debrief read like a log: coordinates "(9,3)", "distance 3 from it; suspicion 2 -> 3 (limit 3)", "tick", ids like `c1`. | `PlainText`: "Detected by camera 1 at step 9: alert meter 3 of 3." Every known failure of every mission is rendered and checked for jargon. | 51 checks |
| P-03 | "tick" is engine vocabulary. | "step" everywhere the player reads. | suite above |
| P-04 | **No feedback while planning**: the only way to learn a route is bad was EXECUTE and watching it fail. | **Live projection** of the plan-so-far using the same engine: "OK Unseen so far" / "! Spotted at step N" / "X Caught at step N by guard 1" / "OK Complete: N steps, k of 3 stars", plus a red ring-cross on the cell where the route breaks. Proven equal to EXECUTE on every mission's reference and known-failure plans. | `projection` checks |
| P-05 | Tutorial text was **cut off mid-sentence** in the top band (my toast padding allowed one line). | Slimmer padding, two full lines; mission title no longer clipped (measured text width). | `ui_suite` |
| P-06 | On failure the new "fail" sting was immediately cut off by the older "detected" sound (my bug). | One closing sound; asserted from the sound log. | suite above |
| P-07 | Layout audit caught the new chip + title pushing EXECUTE off narrow screens. | Title and chip share space and ellipsize. | 90+ screen audit |

## 4. Background reading (what it supports)
* Guard-cone design: games of near-perfect information show the danger zone clearly, and cones blocked by walls communicate hiding better than overlays that ignore walls
  (ours are wall-blocked; the **projection** extends the same idea to the whole route). [Shadow Tactics dynamic detection](https://gamedeveloper.com/design/game-design-deep-dive-dynamic-detection-in-i-shadow-tactics-i-), [stealth building blocks](https://gamedeveloper.com/design/examining-the-essential-building-blocks-of-stealth-play), [Line of Sight Stealth](https://giantbomb.com/wiki/Concepts/Line_of_Sight_Stealth).
* Puzzle onboarding: teach one mechanic at a time and keep the **difficulty curve below the complexity curve**; hints should be partial help, not the solution; playtest widely
  because a too-hard first puzzle loses players. [Sunday](https://sunday.gg/?p=6020), [GameAnalytics on puzzle mistakes](https://www.gameanalytics.com/blog/making-a-puzzle-game-avoid-these-5-common-mistakes), [Apple: onboarding for games](https://developer.apple.com/app-store/onboarding-for-games/), [Roblox onboarding](https://create.roblox.com/docs/production/game-design/onboarding-techniques).
  Our tests already enforce ≤ 2 new mechanics per mission and monotone solver effort; tiered hints came from this reading.
* **Not found:** the search returned nothing usable on Hitman GO or Into the Breach planning UX, so I make no claim about them.

## 5. Still unknown (needs real players)
Whether the tutorial teaches; whether "step" (vs a time unit) is the right word; whether the projection makes the game *too* easy (it tells you when a route fails, not how to fix it,
but that is a design question to test: a "hard mode" without the chip is a cheap option); the true difficulty curve and session length; whether seven missions feel like a game.
