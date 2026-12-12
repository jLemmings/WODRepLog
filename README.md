<p align="center">
  <img src="./assets/icon/app_icon.png" alt="WODRepLog" width="140">
</p>

<h1 align="center">WODRepLog</h1>

<p align="center">
  <a href="#quick-start">Quick Start</a>
  |
  <a href="#features">Features</a>
  |
  <a href="#workout-workflow">Workout Workflow</a>
  |
  <a href="#developer-notes">Developer Notes</a>
  |
  <a href="#release-builds">Release Builds</a>
</p>

WODRepLog is a Flutter workout logging app for setting CrossFit-style timers, recording workout proof videos with overlays, and tracking strength progress over time.

The app is built around one workout session:

1. Pick a format (AMRAP, EMOM, For Time, Tabata), a benchmark, or one of your saved workouts.
2. Adjust the timer and optionally turn on proof-video recording.
3. Run the workout with audio cues, then save your score to the history.
4. Log lifts and review PRs, estimated 1RM progress, and percentage, rep-max, and plate tools.

## Quick Start

Install Flutter, fetch dependencies, and run the app:

```powershell
flutter pub get
flutter run
```

To launch a local Android emulator first:

```powershell
flutter emulators --launch Pixel_10
flutter run
```

The app uses Flutter `3.50.3` and Dart `3.14.3` as declared in `pubspec.yaml`.

## Features

- Workout, History, and Qualifiers tabs, plus Settings from the header. The Qualifiers tab can be hidden in Settings > Features. The Stats tab is off by default and can be enabled in Settings > Features. The app version is shown in Settings > About.
- AMRAP, EMOM, For Time, and Tabata timers with benchmark workouts (Fran, Grace, Cindy, Chelsea, Tabata) and saveable presets.
- Drift-free timing from a monotonic clock, with pause/resume, a configurable start countdown, and a screen that stays awake.
- Audio and haptic cues: countdown beeps, 3-2-1 warnings before each phase change, work/rest changes, halfway, and finish.
- Scoring: a Finish button for For Time, a round counter for AMRAP, and a result sheet for rounds, reps, finish time, and notes.
- Workout history with edit, delete, and best-score markers.
- Optional proof video with athlete, event, workout, and timer burned into the video on Android (Media3) and iOS (AVFoundation).
- Recordings are never lost: if the overlay fails the original video is saved, and if the gallery save fails the video stays in app storage.
- Qualification workouts (Open, quarterfinals, online qualifiers): every attempt with division, score, tiebreak, and leaderboard status, plus best-attempt markers.
- Lift log with edit, delete, notes, time-range filters, PR detection, and an estimated 1RM chart.
- Strength tools: percentage table, best weight per rep count, and a plate calculator.
- kg or lb display, English and German localization, and CSV export and import for backups.

## Workout Workflow

1. Choose a format, benchmark, or saved workout on the Workout tab.
2. Set the timer, name, and countdown. Save it as a preset if you want to reuse it.
3. To film the workout, turn on `Record proof video` and fill in athlete and event.
4. Start. Without recording, the timer runs full screen; with recording, the camera opens and the timer starts after the countdown.
5. When the workout ends, save the result. It appears in the History tab.

Proof videos are processed in Dart and drawn natively: the app records a timeline of start, pause, resume, and finish events, computes the overlay text for every second of video, and the native code only draws it. The overlay therefore matches what actually happened, including pauses.

## Qualifiers Workflow

1. On the Qualifiers tab, tap `+` and enter the event (for example `Open 2026`) and workout (for example `26.1`).
2. Choose the division (Rx, Scaled, Foundations) and how the workout is scored: time (or reps at the cap), reps, rounds + reps, or load.
3. Add the score, an optional tiebreak time, the date, and whether you submitted it to the leaderboard.
4. To film an attempt, tap the camera button (next to a workout, or at the top for a new one). Set the event, workout, division, and timer; recording is on by default. The burned-in overlay shows athlete, event, workout with division (for example `26.1 · Rx`), and the live timer. When you stop, the attempt sheet opens prefilled with the finish time (or capped) or AMRAP rounds, and the attempt is marked as having a video.
5. Use the `+` next to a workout to log another attempt with the same event, workout, division, and scoring. When there are several attempts in one division, the best one is marked.
6. Tap an attempt to edit it; swipe left or long-press to delete it.

## Stats Workflow

Enable the Stats tab in Settings > Features first.

1. Add a lift from the preset list, with weight, reps, date, and notes.
2. Pick a lift and a time range to see the current PR, estimated 1RM trend, and history.
3. Tap an entry to edit or delete it.
4. Open `Percentages & plates` for training percentages, rep maxes, and the plate calculator.

## Backup

Settings > Backup exports three CSV files (lifts, workouts, and qualifiers) through the share sheet. Importing a previous export adds its rows; rows with the same ID replace existing entries. Data is stored in a local SQLite database; lifts from older app versions are migrated automatically on first launch.

## Developer Notes

Run the static analyzer:

```powershell
flutter analyze
```

Run tests (domain logic, database migrations with in-memory SQLite, CSV, the session controller, recording processing, and widget smoke tests):

```powershell
flutter test
```

Code layout:

- `lib/domain/`: pure Dart logic (timer engine, session timeline, cues, overlay text, strength tools, models).
- `lib/data/`: SQLite database and migrations, repositories, CSV, settings.
- `lib/application/`: the workout session controller.
- `lib/services/`: platform channels, recording processing, data export/import.
- `lib/ui/`: screens and widgets.

Regenerate launcher icons after changing the icon assets:

```powershell
flutter pub run flutter_launcher_icons:main
```

Direct Dart and Flutter dependencies in `pubspec.yaml` are pinned to exact versions. `pubspec.lock` is committed so dependency resolution remains reproducible.

## Release Builds

For a local Windows release APK build, install:

- Flutter `3.50.3` or newer compatible with the pinned SDK constraints.
- A JDK with `keytool` on `PATH`.
- Android SDK with platform `android-37`, build tools, and the command-line tools installed (Flutter needs them to strip debug symbols from release builds).

Then run:

```powershell
pwsh ./scripts/build_android_apk.ps1
```

The script detects the Android SDK, updates `android/local.properties`, creates a debug keystore when no release keystore is configured, reads the visible version from `pubspec.yaml`, and computes the Android version code.

To build an Android App Bundle manually:

```powershell
flutter build appbundle
```

To build and install APKs from the bundle:

```powershell
bundletool build-apks --bundle=build/app/outputs/bundle/release/app-release.aab --output=build/app/outputs/apk/release/wodreplog.apks
bundletool install-apks --apks=build/app/outputs/apk/release/wodreplog.apks --device-id=DEVICE_ID
```

## Continuous Delivery

Releases are managed by [release-please](https://github.com/googleapis/release-please). Do not edit the `version` in `pubspec.yaml` by hand.

1. Every push to `master` runs the **Release and Publish** workflow. release-please reads the [Conventional Commits](https://www.conventionalcommits.org/) since the last release and opens or updates a release PR titled `chore(master): release x.y.z`. That PR bumps `pubspec.yaml`, `.release-please-manifest.json`, and `CHANGELOG.md`.
2. Merging the release PR tags the commit as `v<major.minor.patch>` and creates the GitHub Release. The same workflow run then builds and signs the app bundle and uploads it to the configured Google Play track.

If the release exists but the Play upload failed, manually run **Release and Publish** from `master` with `publish_existing_release` enabled. It publishes the version currently in `pubspec.yaml`, and its `v<version>` tag must already exist.

Configuration lives in `release-please-config.json` and `.release-please-manifest.json`. By default, the workflow uses `GITHUB_TOKEN`, so the release PR does not trigger other workflows. To run CI on it, add a `RELEASE_PLEASE_TOKEN` repository secret (a fine-grained PAT with contents and pull-request write access).

## Commit Guidelines

All commits on `master`, including commits from bots, must follow [Conventional Commits](https://www.conventionalcommits.org/). release-please uses them to choose the next version and write the changelog.

| Type | Effect on release |
| --- | --- |
| `feat:` | minor bump (`0.1.5` → `0.2.0`) |
| `fix:`, `perf:` | patch bump (`0.1.5` → `0.1.6`) |
| `feat!:` / `BREAKING CHANGE:` footer | minor bump while < 1.0, major bump afterwards |
| `build:`, `ci:`, `chore:`, `docs:`, `refactor:`, `style:`, `test:` | no release on their own |

Automated commits follow the same rules:

- **Renovate** uses semantic commits with the `deps` scope: `fix(deps):` for Flutter pub dependencies (shipped in the app), `build(deps):` for Android/Gradle, `ci(deps):` for GitHub Actions, and `chore(deps):` for lock file maintenance.
- **release-please** opens `chore(master): release x.y.z` PRs.

When you squash-merge a PR, the PR title becomes the commit message, so the title must follow the same format.
