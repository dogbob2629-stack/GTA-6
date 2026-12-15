# Android build — GTA VI Fan Project

## Current Android target

- Engine: Godot 4.4.1.
- Export preset: `Android`.
- Artifact path: `build/android/GTA_VI.apk`.
- Display name: `GTA VI`.
- Android application ID: `com.dogbob2629.gtavi_fanproject` (distinct package ID for this unofficial fan project).
- ABI: ARM64.
- Minimum Android API: 23.
- Target Android API: 34 (Godot 4.4.1 default).
- Renderer: Godot Compatibility / OpenGL ES 3.
- Internet permission: disabled; single-player remains offline.
- Existing custom app icon is retained unchanged.

## Build requirements

1. Install Godot 4.4.1 and matching Android export templates.
2. Install Android SDK Platform 35 and the required build-tools/platform-tools.
3. In Godot Editor, open Editor Settings → Export → Android and configure the SDK paths.
4. Open Project → Export, select the Android preset, and export a debug APK.
5. Install the APK on a test Android device and verify touch controls, pause/resume, saves, sound, graphics profiles, memory use and thermal behaviour.
6. For store distribution, configure a private release keystore locally. Never commit keystore files, passwords, signing credentials or private keys to this repository.

## Important status

The repository now contains an Android export preset, but this is not yet a built or device-tested APK. The current headless CI validates project import and game smoke tests; it does not replace Android export-template setup or real-device testing.

This is an unofficial fan project. The display label is user-requested; it does not imply affiliation with or endorsement by Rockstar Games. The original project icon is intentionally unchanged.
