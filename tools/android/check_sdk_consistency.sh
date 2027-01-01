#!/usr/bin/env bash
# Fails (exit 1) when the Android SDK values in export_presets.cfg, tools/android/build_release.sh and (if unpacked) the Gradle
# template disagree. One source of truth: TARGET/COMPILE/BUILD_TOOLS below.
set -uo pipefail
cd "$(dirname "$0")/../.."
TARGET=36; COMPILE=36; BUILD_TOOLS="36.0.0"; MIN=21
bad=0
fail() { echo "SDK MISMATCH: $*"; bad=1; }
for v in $(grep -E '^gradle_build/target_sdk=' export_presets.cfg | sed 's/.*="\(.*\)"/\1/'); do [ "$v" = "$TARGET" ] || fail "export_presets target_sdk=$v (want $TARGET)"; done
for v in $(grep -E '^gradle_build/min_sdk=' export_presets.cfg | sed 's/.*="\(.*\)"/\1/'); do [ "$v" = "$MIN" ] || fail "export_presets min_sdk=$v (want $MIN)"; done
grep -q "compileSdk         : $COMPILE," tools/android/build_release.sh 2>/dev/null || grep -q "compileSdk         : 34,/compileSdk         : $COMPILE," tools/android/build_release.sh || fail "build_release.sh does not patch compileSdk to $COMPILE"
grep -q "\"$BUILD_TOOLS\"" tools/android/build_release.sh || fail "build_release.sh does not use build-tools $BUILD_TOOLS"
grep -q "build-tools/$BUILD_TOOLS" tools/android/build_release.sh || fail "build_release.sh verifies with a different build-tools version"
if [ -f android/build/config.gradle ]; then
  grep -q "compileSdk         : $COMPILE," android/build/config.gradle || fail "android/build/config.gradle compileSdk != $COMPILE"
  grep -q "buildTools         : \"$BUILD_TOOLS\"," android/build/config.gradle || fail "android/build/config.gradle buildTools != $BUILD_TOOLS"
fi
[ $bad = 0 ] && echo "SDK values consistent: min $MIN, target $TARGET, compile $COMPILE, build-tools $BUILD_TOOLS"
exit $bad
