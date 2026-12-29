# Eclipse Hunter — Build and Delivery

## Current target

- Engine: Godot 4.8, GDScript, GL Compatibility renderer.
- Target: Android, landscape, ARM64.
- Build: GitHub Actions on a standard Linux runner.
- Cost policy: public-repository standard runners; no paid builder, API key, asset marketplace, or metered service.
- Art: original procedural geometry and materials; no franchise-derived characters or assets.

## Playable first chapter

The first chapter is a third-person exploration adventure in the Veilwood. The player explores a compact ruin valley, discovers three ancient seals, uses a magical pulse and a shadow companion to awaken them, then reaches the Eclipse Altar to complete the chapter. It includes touch controls, keyboard fallback, a short traversal transformation, progression, crystals, and local save/load.

This first slice deliberately prioritizes exploration, puzzle progression, responsive controls, and a stable Android build. It is not represented as a finished commercial-scale RPG.

## Automated validation

The Android workflow:
1. Installs Java 17 and the Android SDK toolchain.
2. Downloads the official Godot 4.8 editor and matching export templates.
3. Imports and parses the project headlessly.
4. Exports a debug-signed ARM64 APK.
5. Verifies APK signature and package metadata.
6. Uploads the APK as a workflow artifact for 14 days.

## Delivery gates

- **Implemented:** project files and the first playable chapter.
- **Build verified:** only after the GitHub Actions export and APK verification steps succeed.
- **Device verified:** only after installation and runtime testing on a physical Android device.
- **Final APK:** only after the build artifact exists and the exact artifact is made available.

A successful cloud build does not prove performance or compatibility on every Android device.
