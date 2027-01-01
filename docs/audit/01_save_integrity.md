# 01 Save integrity
**Status: PASS (automated).** Commands: `godot --headless --path . -s res://tools/run_suite.gd -- save` → **102 passed, 0 failed**.
- Transactional write: `SaveManager.save()` serialises → re-parses → `inspect()`s the bytes **before** touching disk; an invalid document is refused with stage `validate` and nothing is written. Then temp write → verify read-back → backup from the *valid* primary → rename. Structured result `last_result = {ok, stage, message}` (stages: validate, write_temp, verify, commit, locked, done).
- Recovery: corrupt primary → valid backup used and the UI shows "Save recovered from backup. Your latest progress may be missing." (dismissible); both corrupt → defaults, primary untouched until a valid save replaces it; an invalid file is never copied over a good backup.
- Future version: write-locked, byte-for-byte preserved, banner "This save was created by a newer version. Update the game to continue."
- Migrations: v1 → v2 tested; per-section validation keeps valid sections when one is bad (settings, progress, challenges, drafts).
- Evidence: `FaultyFS` fault injection (error/torn/corrupt/crash on every op), exhaustive crash after each of the 14 fs ops, 25 trials × 8 saves of random faults. Screenshots: `docs/screenshots/portrait/*/p_14_*`, `p_15_*`.
- Not done: no on-device low-storage / process-kill test (**NOT RUN**).
