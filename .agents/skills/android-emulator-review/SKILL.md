---
name: android-emulator-review
description: Rebuild a changed Flutter app on a visible Android emulator, open the affected screen, and verify what is in the foreground for Milan to inspect.
---

# Review a screen on Android

1. Select a visible emulator from `adb devices -l`. Use a separate emulator per changed app when available. If one needs starting, choose an installed AVD with `emulator -list-avds` and launch `emulator -avd "$avd"` directly as a one-time process. Leave it closed if Milan quits it.
2. From the app root, run `flutter pub get` and `flutter build apk --debug --no-pub`. Set `serial` to the chosen device ID and `package` to this app's `applicationId` from `android/app/build.gradle.kts`.
3. Wait for Android to finish booting, then replace-install and relaunch the debug build. Keep the existing app data. If installation fails, stop and report the error.

   ```sh
   adb -s "$serial" install -r build/app/outputs/flutter-apk/app-debug.apk
   adb -s "$serial" shell am force-stop "$package"
   adb -s "$serial" shell am start -W -n "$package/.MainActivity"
   ```

4. Navigate to the affected screen. Check the resumed activity with `adb -s "$serial" shell dumpsys activity activities` (look for `topResumedActivity` or `mResumedActivity`). Check the visible screen title or content in the emulator or a current screenshot. Flutter screens share an activity, so verify both the package and the screen.
5. Report the emulator serial, foreground package and visible screen. Leave the app and emulator running for inspection.
