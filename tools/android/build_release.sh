#!/usr/bin/env bash
# Builds a SIGNED release APK and AAB and verifies them. Needs (all outside the repo, never committed):
#   GODOT        Godot 4.3 binary                      JAVA17_HOME  a JDK 17 (Godot 4.3 Gradle requirement)
#   ANDROID_SDK  SDK with build-tools;36.0.0, platforms;android-36, platform-tools, cmdline-tools
#   PH_KEYSTORE  path to YOUR release keystore         PH_KEY_ALIAS alias in it
#   PH_KEYSTORE_PASSWORD  its password (store and key password must match)
# Create the keystore once, keep it and its password private and backed up (losing it can block updates):
#   keytool -genkeypair -v -keystore perfect-heist-release.keystore -alias perfectheist -keyalg RSA -keysize 4096 -validity 9125
# Prefer Google Play App Signing: the key above then only needs to be your *upload* key.
set -euo pipefail
for v in GODOT JAVA17_HOME ANDROID_SDK PH_KEYSTORE PH_KEY_ALIAS PH_KEYSTORE_PASSWORD; do
  [ -n "${!v:-}" ] || { echo "missing env var $v (see header)"; exit 2; }
done
[ -f "$PH_KEYSTORE" ] || { echo "keystore not found: $PH_KEYSTORE"; exit 2; }
cd "$(dirname "$0")/../.."
tools/android/check_sdk_consistency.sh   # fails the build if the preset, this script and the Gradle template disagree
case "$(cd "$(dirname "$PH_KEYSTORE")" && pwd)/" in "$(pwd)/"*) echo "refusing: keystore is inside the repository"; exit 2;; esac
export JAVA_HOME="$JAVA17_HOME" PATH="$JAVA17_HOME/bin:$PATH"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$PH_KEYSTORE" GODOT_ANDROID_KEYSTORE_RELEASE_USER="$PH_KEY_ALIAS" GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$PH_KEYSTORE_PASSWORD"
SETTINGS="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-4.3.tres"
mkdir -p "$(dirname "$SETTINGS")"
cat > "$SETTINGS" <<EOS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_SDK"
export/android/java_sdk_path = "$JAVA17_HOME"
EOS
mkdir -p build android/build
if [ ! -f android/.build_version ]; then   # one-off: unpack the Gradle project template shipped with the export templates
  python3 -I -c "import zipfile,os,sys;zipfile.ZipFile(os.path.expanduser('~/.local/share/godot/export_templates/4.3.stable/android_source.zip')).extractall('android/build')"
  echo -n 4.3.stable > android/.build_version
  chmod +x android/build/gradlew; touch android/build/.gdignore
  sed -i 's/compileSdk         : 34,/compileSdk         : 36,/; s/buildTools         : .34.0.0.,/buildTools         : "36.0.0",/' android/build/config.gradle
  printf 'org.gradle.parallel=false\norg.gradle.workers.max=2\n' >> android/build/gradle.properties
fi
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Android" build/perfect-heist-release.apk
for attempt in 1 2 3 4; do   # Maven Central occasionally answers 429; Gradle caches what it fetched, so retrying converges
  rm -f build/perfect-heist-release.aab
  "$GODOT" --headless --path . --export-release "Android AAB" build/perfect-heist-release.aab && [ -f build/perfect-heist-release.aab ] && break
  echo "AAB attempt $attempt failed; retrying in 90s"; sleep 90
done
BT="$ANDROID_SDK/build-tools/36.0.0"
"$BT/apksigner" verify --verbose --print-certs build/perfect-heist-release.apk | grep -E "^Verif|certificate (DN|SHA-256)"
"$BT/zipalign" -c 4 build/perfect-heist-release.apk && echo "zipalign OK"
"$JAVA17_HOME/bin/jarsigner" -verify build/perfect-heist-release.aab | head -1
"$BT/aapt2" dump badging build/perfect-heist-release.apk | grep -E "^(package|sdkVersion|targetSdkVersion|uses-permission)"
ls -l build/perfect-heist-release.apk build/perfect-heist-release.aab
