# CodeNeo

Track LeetCode, Codeforces and CodeChef contests in one Flutter app. See the next start in local time, schedule reminders and compare your recent activity across platforms. You can use the schedule without entering any handles.

<p>
  <img src="docs/screenshots/dashboard.png" width="30%" alt="Upcoming contest and platform filters">
  <img src="docs/screenshots/alerts.png" width="30%" alt="Contest reminder settings">
  <img src="docs/screenshots/widget.png" width="30%" alt="Android home screen widget preview">
</p>

## Using CodeNeo

- **Dashboard** shows the next contest, live events and recent contests. Tap a title to open the contest page. The calendar button opens a draft with the title, link, start and end. Review it before saving. If no native editor is available, CodeNeo tries Google Calendar in the browser.
- **Rankings** compares submission counts over the last seven UTC days, including today, with the previous seven. Ratings are shown separately for each platform. Open **All contests** for the full available rated history, or **Friends** to compare public ratings on the same platform.
- **Notifs** controls reminders at 24, 12, 5 and 1 hour before a contest, 30 minutes before, and at the start. You can mute individual platforms or contests. Use **Send test notification** to check delivery. When an upcoming contest is available, tapping the test opens its page.
- **Profile** lets you edit your handles, review the activity heatmap and see which platforms contributed to submission totals. The overall acceptance rate divides accepted attempts by total judged attempts from available sources.

In **Profile**, select **CF** to see 365 days of Codeforces activity. Switch between **Local time** and **Public (UTC+3)** to change the day boundary. Light green marks attempts without a solve. Darker greens count distinct problems solved that day. Any submission counts toward a streak. The table counts each solved problem once per period, using the public submission history.

### Android home screen widgets

- **Next contest** shows the next start or a live contest’s end in local time. Preview it from the widget icon in the Dashboard toolbar.
- **Activity heatmap** shows 18 weeks and the current streak. Preview it from the widget icon beside the Profile heatmap. It follows your selected platform and time setting. Tap the widget to open Profile.

Choose **Add widget** in either preview or find CodeNeo in the launcher’s widget picker. Both widgets use the last data saved by the app. Open CodeNeo and pull down to refresh the data.

## Refreshes and privacy

CodeNeo fetches public data directly from the selected platforms. It saves handles, friends, settings, profiles, rating history and a contest cache on the device. Looking up a handle sends it to the corresponding platform. Adding a friend sends no invitation.

Pull down to refresh. CodeNeo also refreshes on launch and when returning after 30 minutes since the last automatic refresh. The bottom of the dashboard shows each feed’s last successful sync. A failed refresh keeps saved contests available and flags the affected platform. The widget and reminders use the last known schedule. Open the app periodically to pick up newly announced contests and time changes.

Android notifications need permission. Without precise alarm access, delivery can be delayed. Contest times use the device time zone. The combined heatmap uses local dates for Codeforces and the calendars supplied by LeetCode and CodeChef. Rankings uses UTC days. The app reads CodeChef profile HTML and embedded data, so layout changes and incomplete public histories can affect results.

CodeChef’s acceptance rate comes from its separate public submission listing. Each refresh checks the profile. If the solved count and daily activity are unchanged, CodeNeo reuses complete totals for up to 10 minutes and shows when it checked them. Pending verdicts prevent reuse. If CodeChef rate limits the listing, CodeNeo keeps the last complete totals and shows when to try again. It honors the server’s retry time or waits two minutes if none is supplied. This cooldown survives app restarts.

## Development

The Android build was tested with Flutter 3.47.7, Dart 3.13.5 and JDK 17. Install the Android SDK and check the toolchain with `flutter doctor`.

```sh
flutter pub get
flutter run
```

Run the local checks and build the APK with

```sh
flutter analyze
flutter test
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. Signed release builds read `android/key.properties` locally or `ANDROID_KEYSTORE_*` environment variables in CI; without them, local/PR checks fall back to the debug key. See [CONTRIBUTING.md](CONTRIBUTING.md) for contributor guidelines and release steps.

[GitHub Actions](.github/workflows/ci.yml) runs analysis, tests and a release build on pushes and PRs, and checks the Android widget bridge and notification scheduling on Android 11 and 15 emulators for pull requests, weekly schedules and manual runs. Tag-based Play Store releases run via [release.yml](.github/workflows/release.yml). To run the [Android integration test](integration_test/android_test.dart) locally, use a clean emulator. It replaces test reminders and the widget schedule.

```sh
flutter test integration_test/android_test.dart -d emulator-5554
```

The app uses Provider for state, shared preferences for local data, and an Android method channel for calendar drafts and launcher widgets. Space Grotesk is bundled under the [SIL Open Font License](assets/fonts/OFL.txt).

## License

CodeNeo is licensed under the [GNU General Public License v3.0](LICENSE).

Third-party platform names and logos in `assets/logos/` remain the property of their respective owners (Codeforces, LeetCode and CodeChef) and are not covered by the GPLv3 license. CodeNeo is an independent project and is not affiliated with those platforms.
