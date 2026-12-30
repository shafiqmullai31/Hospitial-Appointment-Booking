# Installation

1. Install Flutter (stable), Android Studio (SDK 36), Node 20+, Java 21+, Python 3.
2. `flutter doctor` until the platforms you need are green.
3. In the project folder: `python tool/setup.py`.
4. `flutter analyze` then `flutter test`.
5. Run with emulators as in the README, or configure a real project (document 9).

`setup.py` expects the Kotlin Gradle file `android/app/build.gradle.kts`, which current `flutter create` produces.
Android 7.0 (API 24) or newer is required. Local reminders are skipped on web.
If `flutter pub get` reports a version conflict, run `flutter pub upgrade --major-versions` and re-run analyze.
