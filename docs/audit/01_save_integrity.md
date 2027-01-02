# 01 Save integrity
**Status: PASS (automated).** Commands: `godot --headless --path . -s res://tools/run_suite.gd -- save` → **102 passed, 0 failed**.
- Transactional write: `SaveManager.save()` serialises → re-parses → `inspect()`s the bytes **before** touching disk; an invalid document is refused with stage `validate` and nothing is written. Then temp write → verify read-back → backup from the *valid* primary → rename. Structured result `last_result = {ok, stage, message}` (stages: validate, write_temp, verify, commit, locked, done).
- Recovery: corrupt primary → valid backup used and the UI shows "Save recovered from backup. Your latest progress may be missing." (dismissible); both corrupt → defaults, primary untouched until a valid save replaces it; an invalid file is never copied over a good backup.
- Future version: write-locked, byte-for-byte preserved, banner "This save was created by a newer version. Update the game to continue."
- Migrations: v1 → v2 tested; per-section validation keeps valid sections when one is bad (settings, progress, challenges, drafts).
- Evidence: `FaultyFS` fault injection (error/torn/corrupt/crash on every op), exhaustive crash after each of the 14 fs ops, 25 trials × 8 saves of random faults. Screenshots: `docs/screenshots/portrait/*/p_14_*`, `p_15_*`.
- Not done: no on-device low-storage / process-kill test (**NOT RUN**).

## Phase 3 scenario matrix (`savematrix_suite`, 51 checks; each scenario also asserts "save after recovery, restart, loads cleanly")
| ID | Scenario | Result |
|---|---|---|
| M01–M05 | missing/valid/corrupt combinations of primary and backup | PASS (fresh / backup / primary as specified) |
| M06, M11 | both corrupt; empty primary with no backup | PASS → fresh defaults, no crash |
| M07, M08, M09, M10 | empty file, truncated file, wrong root type, object without version, each with a valid backup | PASS → backup recovered |
| M12, R01 | the unreadable primary is quarantined (`.corrupt`) and never overwrites the good backup; recovery → save → restart loads the newest data | PASS (negative control: disabling quarantine fails both) |
| C01–C08 | missing optional fields, unknown fields, out-of-range stars/ui scale/volume, wrong types, duplicate challenges, non-object section, negative ticks | PASS → sanitised, then re-saved to a file with zero load issues |
| H01, H02 | v1 migrates to v2 keeping progress and settings; versions 0 and −1 rejected | PASS |
| F01 | future version: locked, save refuses, file untouched byte-for-byte | PASS |
| S01–S03 | write error (permission/read-only), rename refused, disk full mid-write: structured result with stage, good save unchanged, state stays dirty, retry is safe and idempotent, partial temp cleaned | PASS |
| T01 | stale `.tmp` / `.bak.tmp` left by a killed process | PASS (ignored on load, overwritten by next save) |
**Known minor limitation (not fixed):** `.corrupt` is written once; a second, different unreadable primary is overwritten without a new quarantine copy. Low severity (the good backup is never touched).
