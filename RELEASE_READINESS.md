# Perfect Heist — Android Release Readiness

> **Last verified against commit `2657496` (0.11.0).** Volatile facts here are owned by source or by the document named in `docs/SOURCE_OF_TRUTH.md`.

**Verdict (2026-12-31): build and packaging are release-grade; the game is NOT yet release-ready because it has never been run on a device.**
A signed Play bundle (AAB, **target API 36**, minSdk 21, **no permissions**) and a matching signed universal APK build and verify with the official
Android tools. Nothing marked *Not verified* below should be assumed to work. Device validation is a separate activity from everything in this file.

## 1. Facts about the artifacts (inspected on the 0.11.0 / code 5 build output)

| Item | Value | How verified |
|---|---|---|
| Play bundle | `build/perfect-heist-release.aab` (≈ 45.5 MB, arm64-v8a + armeabi-v7a) | `tools/android/build_release.sh`; `bundletool validate` |
| Sideload APK | universal APK derived **from the bundle** (same code/manifest as Play serves), ≈ 45.7 MB | `bundletool build-apks --mode=universal` |
| Version | code 5, name 0.11.0, package `org.perfectheist.game` (**placeholder id**: decide before the first upload, it cannot change afterwards) | manifest dump |
| SDK levels | **minSdk 21, targetSdk 36, compileSdk 36** | `bundletool dump manifest`, `aapt2 dump badging` |
| Permissions | **none** (no INTERNET, storage, camera, microphone, location) | manifest dump: no `uses-permission` |
| Signature | APK: **v1 + v2 + v3 true** (apksigner 36.0.0), zip-aligned; AAB: jarsigner verified. Signed with a *release-type* key (see R-02) | official `apksigner`, `zipalign`, `jarsigner` |
| Test status | see `TEST_MATRIX.md` (full regression 0 failures) | `./run_tests.sh` |

## 2. Release gates

| ID | Sev | Gate | Evidence / reason | Status |
|---|---|---|---|---|
| R-01 | P1 | Release signing v1–v3 | Official build-tools 36.0.0 installed from `dl.google.com` (allowed by the owner). APK verifies v1+v2+v3; v1 present so API 21–23 installs are no longer blocked by the signature scheme. | **Fixed, verified** |
| R-02 | P1 | Release keystore | A throw-away release-type keystore was generated **in the build sandbox, outside the repo, not committed and not retained**, to prove the pipeline. **The owner must create and safeguard the real keystore** (command in `tools/android/build_release.sh`); `build_release.sh` refuses a keystore inside the repo. Prefer *Play App Signing* so this key is only an upload key. | **Pipeline done; owner action required** |
| R-03 | **P0 for release** | Device validation | Never run on hardware. Unknown: install, launch time, frame rate, touch feel, pinch smoothness, font fallback, safe-area insets, back button, pause/resume, memory, battery/thermal, low-end GPU rendering. See checklist §3. | **Open — not doable from this environment** |
| R-04 | P1 | Lifecycle | Handlers exist and are tested with synthetic notifications on desktop; real Android background/kill not observed. | Verified on desktop, not on device |
| R-05 | P2 | Storage failure handling | Fault-injection proves failed writes never destroy the last good save and surface a banner; real Android disk-full not observed. | Verified on desktop, not on device |
| R-06 | P1 | minSdk vs signature scheme | v1+v2+v3 signatures now cover API 21+. Installing on an API 21–23 device not observed. | **Fixed in the build; not device-verified** |
| R-07 | P1 | Target API / Play policy | Google's page (fetched 2026-12-31): *since 2026-08-31 new apps and updates must target API 36.* The build targets 36. Godot 4.3's template defaults to 34; `build_release.sh` patches `compileSdk`/`buildTools` to 36 / 36.0.0 and passes `target_sdk=36`; `tools/android/check_sdk_consistency.sh` fails the build if the preset, script and Gradle template disagree. **Android 16 behaviour changes** (edge-to-edge always on, orientation restrictions ignored on ≥ 600 dp screens) are *not* verified on device — see §3. Godot 4.3 is an old engine for API 36: a newer Godot (4.4+/4.5) would be the lower-risk long-term path. | **Built to 36; behaviour not verified** |
| R-08 | P2 | Package / identity / store assets | Package id and icon are placeholders/generated. Privacy policy and store-listing/data-safety drafts now exist (`docs/`). **Missing:** feature graphic, store-dimension screenshots, a hosted privacy-policy URL and contact address, publisher account. | Partly done |
| R-09 | P2 | Performance budget | Desktop micro-measurements only (preview cached read 0.004 ms; vision for all guards 0.28–0.56 ms per redraw). Mobile frame time not measured. | **Open** |
| R-10 | P2 | Accessibility on device | Contrast, 48 dp touch floor, Reduce motion and non-colour cues are tested; TalkBack/focus order not addressed (X-06). | **Open** |
| R-11 | P2 | Android 16 large-screen orientation | The game is portrait-only, so Android 16 ignoring orientation locks on tablets/foldables ≥ 600 dp matters less; the 800×1280 portrait layout is audited in `ui_suite` but has never been looked at on a tablet or emulator. | **Open — look on a tablet emulator/device** |

## 3. What a device test must record (checklist for R-03, R-07, R-11)
For each device (≥ 3: low-end, mid, high; one 16:9, one 20:9; plus **one Android 16 device/emulator and one tablet**): model + Android version + screen
size → install (adb or sideload) · cold start time · menu → mission → plan → execute → debrief without a crash · path preview, pinch/pan feel and mis-taps
per 20 taps · slider dragging · back button at every level · home-button pause then resume (plan restored?) · swipe-kill then relaunch (draft/save intact?) ·
confirm the portrait lock (rotate the device: the UI must stay upright) · **status bar / navigation bar overlap under edge-to-edge (API 35+)** · notch/cutout overlap · airplane mode
(must be identical) · low storage (expect the banner) · frame time/ANR over a 5-minute session · battery/thermal · real millimetre size of a button and a
zoom-1 board cell (X-05).

## 4. Reproducing the build
```
export GODOT=/path/to/godot-4.3 JAVA17_HOME=/path/to/jdk-17 ANDROID_SDK=/path/to/sdk          # SDK: build-tools;36.0.0, platforms;android-36, platform-tools
export PH_KEYSTORE=/outside/repo/perfect-heist-release.keystore PH_KEY_ALIAS=perfectheist PH_KEYSTORE_PASSWORD=...
tools/android/build_release.sh      # -> build/perfect-heist-release.apk (sideload only) + build/perfect-heist-release.aab (API 36, Play)
```
The AAB export runs Gradle and downloads dependencies from Maven Central; it occasionally answers HTTP 429 — the script retries (Gradle caches what it
fetched). The non-Gradle APK that Godot 4.3 produces targets API 34; for a **sideload build that matches what Play would serve**, derive a universal APK
from the AAB with `bundletool build-apks --mode=universal --ks=<keystore> ...`. No signing material is committed (`.gitignore` excludes `build/`,
`android/build/`).
