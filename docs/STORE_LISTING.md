# Perfect Heist — Store listing, age-rating self-assessment, data-safety answers

> **Last verified against commit `2657496` (0.11.0).** Volatile facts here are owned by source or by the document named in `docs/SOURCE_OF_TRUTH.md`.

*Draft prepared 2026-12-31. These are the **answers the game supports**; the rating itself is issued by the store's questionnaire (IARC on Google Play), never by us. Verify every statement against the shipped build before submitting.*

## Age suitability (target: suitable for 9+)

| Questionnaire topic | Answer for this build | Evidence |
|---|---|---|
| Violence / blood / gore / weapons | **None.** Guards and cameras only *notice* the player; failure is a "mission failed" screen. No attacks, no harm, no weapons. | no such assets or rules exist (`src/sim`, `src/ui`) |
| Crime theme | **Mild, cartoon-style stealth heist** (taking a target and escaping unseen). No instruction in real-world crime; abstract top-down grid; no real brands or people. | game design; `GAME_DESIGN_AUDIT.md` |
| Sexual content, nudity, romance | None | — |
| Profanity / crude humour | None | all strings are in `src/ui/main.gd`, `missions/*.json` |
| Drugs, alcohol, tobacco | None | — |
| Gambling / simulated gambling / loot boxes | None | no randomness, no currency; deterministic puzzle |
| In-app purchases / ads | **None** | `SSOT.md` forbids both until an owner decision |
| Online interaction / chat / user-generated content / location sharing | **None** (no network permission at all) | manifest dump: no `uses-permission` |
| Personal data collected or shared | **None** | `PRIVACY_POLICY.md` |
| Fear / intense scenes | Mild tension only (a guard "spotting" the player); no scary imagery | screenshots in `docs/screenshots/` |

**Conclusion.** Nothing in the content or mechanics conflicts with a 9+ audience; the only descriptor a questionnaire is likely to raise is a *mild theft/crime theme*. **Open:** the official rating must still be obtained from the store questionnaire, and a human should look at the final art/text once with an age-appropriateness eye (not done by tooling).

**Reading level.** Instructions use short sentences and a "How to play" sheet with symbols; the longest briefing is under 40 words. A 9-year-old reading level was *intended* but not user-tested.

## Google Play "Data safety" answers
* Does the app collect or share user data? **No.**  Data encrypted in transit / deletion request: not applicable (no data leaves the device).
* App access: all functionality available without login. Ads: **No.** Government/financial/health features: **No.**
* Target audience: if "includes children" is chosen, the *Families* policy applies: no ads or SDKs are present, which satisfies it; confirm in Play Console.

## Listing text (draft)
**Title:** Perfect Heist
**Short description (80 chars):** Plan the perfect crime on paper, then watch it unfold — no luck, only planning.
**Full description:** Study the guards. Time the cameras. Grab the keycard, take the target, vanish through the exit — without being seen. Perfect Heist is a calm, tactical puzzle game: you plan every step in advance, press Execute, and watch your plan play out exactly as simulated — no dice, no reflexes. Twelve handcrafted missions in three chapters teach patrols, doors and keycards, camera panels, noisemakers and intel one idea at a time. Earn up to three stars per mission: finish, never be seen, and beat the par time. Works fully offline. No ads, no purchases, no data collected.

## Store assets (produced, in `docs/store/`)
`icon_512.png`, `feature_graphic_1024x500.png` (composed from a real game render + original text), and five 1920×1080 **landscape screenshots of the old UI — these no longer represent the game and must be regenerated in portrait before any submission**
(plan, detection moment, zoom, mission list, how-to-play). **Still missing:** a promo video, tablet-specific screenshots (7"/10"), localised text, a hosted privacy-policy URL.
