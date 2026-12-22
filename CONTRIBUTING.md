# Contributing to CodeNeo

Thanks for your interest in contributing to **CodeNeo**! This guide covers local setup, project layout, testing, and how to submit changes.

---

## Prerequisites

- **Flutter** `3.47.7` (with bundled Dart `3.13.5`)
- **JDK** `17`
- **Android SDK** (for running or building Android targets)
- Run `flutter doctor` to verify your toolchain before starting.

---

## Getting Started

1. **Fork and clone** the repository:
   ```sh
   git clone https://github.com/<your-username>/codeNeo.git
   cd codeNeo
   ```
2. **Create a branch** from `main`:
   ```sh
   git checkout -b fix/your-short-description
   ```
3. **Install dependencies and run**:
   ```sh
   flutter pub get
   flutter run
   ```

> **Signing note:** You do **not** need a release keystore for development or PRs. Without `android/key.properties`, debug and unsigned release checks build automatically using debug keys. Never commit `*.jks`, `*.keystore`, or `android/key.properties`.

---

## Project Structure

```text
lib/
  core/          # API constants, theme/colors/typography, platform utilities
  data/
    models/      # Contest, profile, notification settings, heatmap models
    repositories/# Caching and feed orchestration
    services/    # Codeforces, LeetCode, CodeChef, notifications, widget bridges
  providers/     # Provider state management
  screens/       # Dashboard, Rankings/Friends, Notifs, Profile, Onboarding
  widgets/       # Shared UI components (heatmap, toggles, glass cards, loaders)
android/
  app/src/main/
    kotlin/.../  # MainActivity method channels, ContestWidget, HeatmapWidget
    res/         # Widget layouts, picker preview layouts/drawables, metadata XML
test/            # Unit and widget tests mirroring lib/
integration_test/# Android emulator integration test (widget bridge & reminders)
docs/            # Screenshots, privacy policy, and Google Play publishing pack
.github/
  workflows/
    ci.yml       # PR/push verification and emulator matrix (API 30 & 35)
    release.yml  # Tag-based signed Play Store & GitHub Release pipeline
```

---

## Development Guidelines

- **Follow repo lints:** Code must pass `flutter analyze` using [`analysis_options.yaml`](analysis_options.yaml) (`package:flutter_lints/flutter.yaml`).
- **Keep changes focused:** One bug fix or feature per PR makes review and bisecting much easier.
- **Preserve offline & partial-failure behavior:** Platform fetches fail independently. Never wipe cached contests or scheduled reminders when a single API request fails.
- **Respect third-party rate limits:** CodeChef does not offer an official API and actively rate-limits (`HTTP 429`). Reuse cached/verified results and avoid extra requests per refresh. Add unit tests for parsing or retry/cooldown changes.
- **Android widgets:** When modifying [`ContestWidget`](android/app/src/main/kotlin/com/contesttracker/contest_tracker/ContestWidget.kt) or [`HeatmapWidget`](android/app/src/main/kotlin/com/contesttracker/contest_tracker/HeatmapWidget.kt), keep both `android:previewLayout` and `android:previewImage` in sync in `android/app/src/main/res/xml/` so launcher widget pickers render accurately.
- **Keep identifiers stable:** Do **not** change `applicationId` (`com.codeneo`), shared preference keys, or notification IDs without a migration plan — changing them breaks updates and drops saved user data/alarms.
- **Formatting:** Run `dart format` only on the files you touch (avoid unrelated formatting churn across existing files).

---

## Testing & Verification

Run the same checks that [`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs before opening a PR:

```sh
flutter analyze
flutter test
flutter build apk --release
```

### Android integration test *(optional locally)*

The CI `android` job runs on API 30 and API 35 emulators for pull requests, weekly schedules, and manual runs. To run it locally, use a **clean emulator** (it writes to the widget schedule and creates/cancels a test reminder):

```sh
flutter test integration_test/android_test.dart -d emulator-5554
```

### Device verification

For UI, notification, widget, or ProGuard/R8 changes, please test the **release** build on a physical device or emulator — release shrinking can catch issues that unit tests and debug builds miss (such as Gson `TypeToken` retention in [`proguard-rules.pro`](android/app/proguard-rules.pro)).

---

## Pull Requests

1. Rebase or merge the latest `main` into your branch.
2. Confirm `flutter analyze`, `flutter test`, and `flutter build apk --release` pass.
3. Open a PR against `main` with:
   - A clear summary of **what** changed and **why**.
   - **Verification steps** you ran (tests, emulator, or device model + Android version).
   - **Before/after screenshots** for any UI or widget changes.
4. Wait for the `verify` and `android` (API 30 & 35) checks in [`ci.yml`](.github/workflows/ci.yml) to pass.

---

## Reporting Bugs & Suggesting Features

Open a GitHub issue with:
- **Bugs:** steps to reproduce, expected vs. actual behavior, device model, Android version, app version, and relevant error text/screenshots (don't include private tokens or passwords).
- **Features:** the problem you're solving and a brief outline of how it should fit CodeNeo's UX and privacy-first local design.

---

## Releases *(Maintainers)*

1. Bump `version:` in [`pubspec.yaml`](pubspec.yaml) (`<versionName>+<versionCode>`, strictly increasing `versionCode`).
2. Commit and push to `main`.
3. Push a matching tag (e.g. `git tag v1.0.1 && git push origin v1.0.1`).
4. [`.github/workflows/release.yml`](.github/workflows/release.yml) validates the tag against `pubspec.yaml`, builds obfuscated signed `.aab` and `.apk` artifacts using the `play-store` GitHub Environment secrets, uploads the bundle to Google Play (`internal` track by default), archives debug symbols/mapping files, and creates a GitHub Release.

---

## License

By contributing to CodeNeo, you agree that your contributions will be licensed under the [GNU General Public License v3.0](LICENSE). Space Grotesk remains under the [SIL Open Font License](assets/fonts/OFL.txt).
