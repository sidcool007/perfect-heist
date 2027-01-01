#!/usr/bin/env bash
# Runs the full headless test suite. Needs Godot 4.3+ (set GODOT=/path/to/godot, or have `godot` on PATH).
# Fails (non-zero) if any check fails OR if the engine printed any script error / parse error, because a script error inside
# a test coroutine can otherwise hide a crash behind a green summary.
set -uo pipefail
cd "$(dirname "$0")"
OUT="$(mktemp)"
"${GODOT:-godot}" --headless --path . --import > /dev/null 2>&1   # fonts/images must be imported once on a fresh checkout
"${GODOT:-godot}" --headless --path . -s res://tests/run_tests.gd 2>&1 | tee "$OUT"
STATUS=${PIPESTATUS[0]}
if grep -qE "SCRIPT ERROR|Parse Error|Compile Error|^ERROR:" "$OUT"; then
  echo "run_tests.sh: engine reported script errors (see above); failing the run." >&2
  rm -f "$OUT"
  exit 1
fi
rm -f "$OUT"
exit "$STATUS"
