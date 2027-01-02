# Localisation readiness

> **Last verified against commit `b20d14c` + this branch.** Status: **groundwork only. English is the only shipped language; no other language is claimed or supported.**

## What exists
- `src/app/strings.gd` + `assets/i18n/en.json` (≈ 290 keys): `Strings.t(key, {named})`, `Strings.n(key, count, {named})` (plural keys `<key>.one` / `<key>.other`), a loud `[[key]]` for a missing key, and a pseudo-locale (`Strings.set_pseudo(true)`: accents, +35 % length, brackets).
- Externalised: every label, button, toast, page title, settings text, legend, help text, dock and sheet text in `main.gd`, `campaign_screen.gd`, `title_screen.gd`; tutorial steps; planner and plan-validator messages; player-readable save messages; event-type words; difficulty words; chapter names.
- Plurals use the plural rule, never `"tick" + "s"`. Named placeholders (`{n}`) are used for new templates; older templates keep positional `%d/%s` (translators must keep the argument order).
- The catalog is included in Android exports (`include_filter` in `export_presets.cfg`).

## Tests (`l10n_suite`, 15 checks)
Catalog integrity; every `Strings.t/n("literal")` in source resolves; no dead catalog entries; **no missing key when every screen, page, sheet and both debriefs are visited**; plural keys symmetric; named placeholders; pseudo-locale keeps `%d` and `[bbcode]`; the pseudo-locale (+35 % text) layout audit at 393×852 and 360×640 over ≈ 30 states finds 0 overflow/overlap/text-fit problems, **and a +200 % negative control does find problems**; a ratchet on remaining untranslated multi-word literals (currently 4, all number-only formats such as `%d / %d`).

## Deferred (not localisable yet)
1. **Mission content** (`name`, `briefing`, `hint`, `learning_outcome`, `skill`, challenge text) lives in `missions/*.json`. Plan: per-language overlay files `missions/<lang>/<id>.json` keyed by mission id.
2. **Debrief wording**: the engine's technical debrief lines (`executor.gd`) are rewritten to player language by `PlainText`'s English regexes. Translating needs catalog entries for each debrief sentence.
3. Plural rules for languages other than English, digits/number formatting, right-to-left layout, font coverage (Barlow covers Latin only; Devanagari etc. need another bundled font — see `ASSETS.md`).
4. Store listing, privacy policy and accessibility text are English only.
5. `%d/%s` positional templates should migrate to named placeholders as strings are revised.
Do not claim a language until the whole game, the store listing and the accessibility text are translated and reviewed.
