# 03 Mission / plan input validation
**Status: PASS (automated).** `run_suite -- schema` → **198 passed, 0 failed**.
- Strict `MissionSchema` (unknown fields rejected; new optional `chapter`, `skill`, `challenges` validated), `PlanValidator`, draft validation; every error is `{code, path, message}`.
- 750 mutated missions, 600+ mutated plans and 600 mutated drafts: none crashes; accepted mutants are built, simulated and searched.
- The UI survives a missing/invalid mission file (`load_mission` shows a message and returns to the menu).
