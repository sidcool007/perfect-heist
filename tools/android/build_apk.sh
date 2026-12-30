#!/usr/bin/env bash
# Builds build/perfect-heist-debug.apk (signed with the debug key; sideload with `adb install` or copy to the phone).
# Run tools/android/setup_android_env.sh once first. Usage: GODOT=/path/to/godot tools/android/build_apk.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
mkdir -p build
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-debug "Android" build/perfect-heist-debug.apk
ls -la build/perfect-heist-debug.apk
