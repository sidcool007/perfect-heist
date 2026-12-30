#!/usr/bin/env bash
# One-time setup so Godot 4.3 can export a signed debug APK WITHOUT the Android SDK (useful where dl.google.com is blocked).
# It builds a tiny "SDK" shim: stub adb/sdkmanager, an apksigner built from the apksig library on Maven Central, a debug
# keystore, the Godot Android export templates and the editor settings. Needs: java (JDK 17+), javac, keytool, curl, python3, unzip.
# If you have a real Android SDK (build-tools + platform-tools) just point Godot at it instead and skip this script.
#
# NOTE: apksig 2.3.0 (the newest on Maven Central) cannot do v1/JAR signing on JDK 17+, so APKs are signed with the v2
# scheme only. That installs on Android 7.0+ (API 24+). For older devices, use a real SDK's apksigner.
set -euo pipefail
SHIM="${ANDROID_SHIM:-$HOME/.perfect-heist-android}"
GODOT_VERSION="${GODOT_VERSION:-4.3}"
TPL_DIR="$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable"
BT="$SHIM/build-tools/34.0.0"
mkdir -p "$SHIM/platform-tools" "$BT" "$SHIM/cmdline-tools/latest/bin" "$SHIM/platforms/android-34" "$TPL_DIR"
HERE="$(cd "$(dirname "$0")" && pwd)"

[ -f "$BT/apksig.jar" ] || curl -fsSL -o "$BT/apksig.jar" https://repo1.maven.org/maven2/com/android/tools/build/apksig/2.3.0/apksig-2.3.0.jar
mkdir -p "$BT/src" && cp "$HERE/ApkSignerCli.java" "$BT/src/"
javac -cp "$BT/apksig.jar" -d "$BT" "$BT/src/ApkSignerCli.java" 2>&1 | grep -v "Picked up" || true
cat > "$BT/apksigner" <<'SH'
#!/usr/bin/env bash
D="$(cd "$(dirname "$0")" && pwd)"
exec java --add-exports java.base/sun.security.x509=ALL-UNNAMED --add-exports java.base/sun.security.pkcs=ALL-UNNAMED \
  --add-exports java.base/sun.security.util=ALL-UNNAMED --add-exports java.base/sun.security.provider=ALL-UNNAMED \
  -Xmx1024M -cp "$D:$D/apksig.jar" ApkSignerCli "$@" 2> >(grep -v "Picked up" >&2)
SH
printf '#!/bin/sh\nexit 0\n' > "$SHIM/platform-tools/adb"
printf '#!/bin/sh\nexit 0\n' > "$SHIM/cmdline-tools/latest/bin/sdkmanager"
printf '#!/bin/sh\nexit 0\n' > "$BT/zipalign"
chmod +x "$BT/apksigner" "$BT/zipalign" "$SHIM/platform-tools/adb" "$SHIM/cmdline-tools/latest/bin/sdkmanager"

[ -f "$SHIM/debug.keystore" ] || keytool -genkey -keystore "$SHIM/debug.keystore" -alias androiddebugkey -keyalg RSA -keysize 2048 \
  -validity 10000 -storepass android -keypass android -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1

if [ ! -f "$TPL_DIR/android_debug.apk" ]; then
  echo "Downloading Godot export templates (~1 GB)..."
  TMP="$(mktemp -d)"
  curl -fL -o "$TMP/t.tpz" "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
  python3 - "$TMP/t.tpz" "$TPL_DIR" <<'PY'
import sys, zipfile, os
z = zipfile.ZipFile(sys.argv[1])
for n in z.namelist():
    if 'android' in n or n.endswith('version.txt'):
        open(os.path.join(sys.argv[2], os.path.basename(n)), 'wb').write(z.read(n))
PY
  rm -rf "$TMP"
fi

JAVA_HOME_GUESS="${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")}"
mkdir -p "$HOME/.config/godot"
cat > "$HOME/.config/godot/editor_settings-${GODOT_VERSION}.tres" <<TRES
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$SHIM"
export/android/java_sdk_path = "$JAVA_HOME_GUESS"
export/android/debug_keystore = "$SHIM/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
TRES
echo "Android shim ready in $SHIM"
