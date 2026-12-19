# I've Moved

A Windows and Mac desktop app that coaches someone through leaving an old
email address. Guided migration, not an unattended login changer.

- **Microsoft Store** listing `9MW1D42X75SR`
- **Mac App Store** bundle `com.ivemoved.app` (team `7WA4F8P743`)
- Paid run product id `com.ivemoved.app.run`

## Build

Flutter **3.44.8** (Dart 3.12.2). On this machine: `C:\src\flutter`.

```
flutter analyze
flutter test
flutter build windows --release
```

Mac App Store packaging is **GitHub Actions on `macos-latest`**, not a Mac
on the desk. See [`packaging/mas/CI-MAS-SETUP.md`](packaging/mas/CI-MAS-SETUP.md).

## Store screenshots

Microsoft: `py packaging/capture_store_stages.py` against
`packaging/store_fixture` (`.example` addresses only).

Mac App Store: render at 1440×900, no window:

```
set IM_SCREENSHOT_OUT=packaging/mas/screenshots
flutter test test/render_store_screenshots_test.dart
```
