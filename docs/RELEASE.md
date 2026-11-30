# StudyMate release build

Signed release for version **1.0.0+1** (versionName `1.0.0`, versionCode `1`).
Application id `com.hasibul.studymates`, label `StudyMate`, `minSdk 26`, `targetSdk 36`,
`compileSdk 37` (required by `flutter_local_notifications` 23.0.1).

## Signing

- Keystore: `D:\StudyMate-keys\studymate-upload.jks` (outside the repository).
- `android/key.properties` holds `storeFile`, `storePassword`, `keyAlias` and `keyPassword`.
  It is git-ignored and must never be committed, copied into the repo or pasted into a chat.
- The release build type uses only `signingConfigs.release`; there is no debug fallback.
  If `android/key.properties` or the keystore is missing, a release build fails with
  `android/key.properties not found; release builds must be signed` (or a missing-keystore
  message). Debug and profile builds never read the file.

> **BACK UP THE KEYSTORE AND PASSWORD; losing it means you can never update the app
> under the same signature.** A new key produces a different app identity, so Play Store
> (or any update path) rejects the update and existing installs cannot upgrade in place.
> Keep the `.jks` and both passwords in two separate safe places.

Signer certificate SHA-256 (upload key, not the Android debug key):

```text
22:79:94:01:FF:49:BD:8B:94:6B:4F:B9:85:D4:0D:03:36:69:5C:C2:FD:52:81:2B:E4:CF:FE:CF:62:09:E7:DD
CN=Hasibul Hasan, OU=Development, O=StudyMate, L=Meherpur, ST=Khulna, C=BD
```

## Build commands

Run from the repository root (`D:\StudyMate`), with a timeout around every command:

```powershell
flutter clean
flutter pub get
flutter analyze
flutter test --fail-fast --reporter expanded
flutter build apk --release
flutter build apk --release --split-per-abi
flutter build appbundle --release
```

Outputs:

- `build/app/outputs/flutter-apk/app-release.apk` (universal, all ABIs)
- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (and `armeabi-v7a`, `x86_64`)
- `build/app/outputs/bundle/release/app-release.aab`

Copy them into the git-ignored `release/` folder with the names in the handover report.
Do not commit APK/AAB files.

R8 minification and resource shrinking stay on. The app rules live in
`android/app/proguard-rules.pro`; `android/app/src/main/res/raw/keep.xml` keeps the
notification icon. Do not add `--obfuscate`.

## Bumping the version

1. Change `version:` in `pubspec.yaml` (for example `1.0.1+2`). The part before `+` is
   versionName, the part after is versionCode.
2. **versionCode must increase on every release** (2, 3, 4, ...). Reusing one means the
   store and the phone treat the build as the same version and refuse the update.
3. Rebuild all three artifacts and rename the copies with the new version.
4. Verify the signer fingerprint is still the upload key (the keystore above).

## Installing on the phone

1. Uninstall the debug build first: a release-signed APK cannot install over a debug-signed
   one (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`). Export CSV first if the old data matters.
2. Install `release/studymate-1.0.0-arm64-v8a.apk` (or the universal APK) by opening it on
   the phone, or with `adb install -r release/studymate-1.0.0-arm64-v8a.apk`.
3. The launcher name is `StudyMate`; the icon is the new indigo/orange logo.

No emulator or device was used during the release build. The owner runs the on-device
checklist from the T-40 handover, especially the notification Pause/Stop actions after
swiping the app away from recents.

## Verifying an artifact

```powershell
# permissions: INTERNET must be absent
& "$env:LOCALAPPDATA\Android\sdk\build-tools\37.0.0\aapt2.exe" dump permissions release\studymate-1.0.0-universal.apk

# signer: CN must not be "Android Debug"
& "$env:LOCALAPPDATA\Android\sdk\build-tools\37.0.0\apksigner.bat" verify --print-certs release\studymate-1.0.0-universal.apk
```
