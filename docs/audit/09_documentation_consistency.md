# 09 Documentation consistency
README, SSOT, CHANGELOG, KNOWN_ISSUES, TEST_MATRIX, RELEASE_CHECKLIST, ASSETS (font use), DESIGN_SYSTEM and `docs/GAME_RULES.md` were updated for the portrait UI, 12 missions and challenges. Superseded landscape-era statements were corrected (see CHANGELOG 0.11.0). Remaining mismatches, if any, are listed in KNOWN_ISSUES.

## Phase 1 governance update
- `docs/SOURCE_OF_TRUTH.md` assigns every volatile fact one owner and classifies every top-level document as Current or HISTORICAL.
- Six point-in-time audits carry a "HISTORICAL — NOT CURRENT" banner linking their replacement (nothing deleted or moved).
- Current documents carry "Last verified against commit"; `tools/check_consistency.py` (51 checks, run in CI) verifies the commit exists, and rejects stale seven-mission / 0.9.0 / 0.10.0 / landscape statements; a negative control was confirmed to fail.
- Rewritten to match source: `DESIGN_SYSTEM.md` (portrait tokens, one sans family), `RELEASE_READINESS.md` (0.11.0/code 5), `ASSETS.md`, `TEST_MATRIX.md` rows, `docs/STORE_LISTING.md`.
- **Still stale by design:** `docs/store/*.png` are landscape images of the old UI (flagged in the store listing; to be regenerated in the store/release phase).
