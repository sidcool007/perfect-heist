# Release checklist — 0.11.0

> **Last verified against commit `2657496` (0.11.0).** Volatile facts here are owned by source or by the document named in `docs/SOURCE_OF_TRUTH.md`.
| Item | Status |
|---|---|
| Full regression `./run_tests.sh` (1819 passed, 0 failed, 1 inconclusive, exit 0) | PASS (see TEST_MATRIX) |
| Portrait orientation, 393×852 baseline, no horizontal overflow | PASS (layout audit) |
| Portrait screenshots at 393×852 and 360×640 from the running build | DONE (`docs/screenshots/portrait/`) |
| Signed AAB (target/compile SDK 36, minSdk 21, no permissions) | see `tools/android/build_release.sh`; final artefacts in the session report |
| Universal APK signed v1–v3 with throw-away key | DONE by script; **not for Play** |
| Real release keystore (owner-held, outside repo) | OPEN — owner action |
| Install + launch + pause/resume + back button on a physical phone | **NOT RUN** |
| Frame-time profile on a named device | **NOT RUN** |
| Human playtest of the 5 new missions and the portrait flow | **NOT RUN** |
| Privacy policy / store listing text | present (`docs/`), store screenshots predate portrait — **need regeneration** |
