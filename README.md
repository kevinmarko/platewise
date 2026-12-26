# Platewise for iPhone and Apple Watch

Make routines, log sets, see the bar loaded for you. Native SwiftUI. No account, no server.

## What it does beyond logging

- Muscle recovery: an estimate from your sets, on the Progress tab.
- Training days: pick your weekdays in Settings, see the next one on Today, with optional reminders.
- After a workout: compared with last time, and a picture of it to share.
- Guided warm-ups from Today and cool-downs after finishing.
- Heart rate zones from your Apple Watch, live and for each finished workout.
- "Listen" reads the steps of an exercise aloud, on iPhone and Watch.
- A drawn, moving figure for most exercises.
- Cardio: runs, rides, rows and more, logged by time and distance with a stopwatch and pace.
- Places: keep the equipment, dumbbells and plates of up to five places, and get weights you can load there.
- Body measurements with their change and a chart, on the Progress tab.
- Workouts from Apple Watch and other apps can be shown in History, read from Apple Health.
- Monthly summary and routine progress: how this month and each exercise compare with before.

## Put it on your iPhone (free Apple account)

1. Open `Platewise.xcodeproj` in Xcode 16 or later.
2. Xcode > Settings > Accounts: add your Apple Account if it is not there.
3. Xcode > Settings > Components: install iOS and watchOS if either shows a Get button. The build needs both, even without a Watch.
4. Click the blue Platewise project, then for each of these targets (Platewise, PlatewiseWidgets, PlatewiseWatch; PlatewiseUITests only if you run the tests): Signing & Capabilities > Team > your name (Personal Team).
   If Xcode says the bundle identifier is taken, change `BUNDLE_PREFIX` in `Config.xcconfig` to something of your own.
5. Connect the iPhone by cable, unlock it and tap Trust. On the iPhone: Settings > Privacy & Security > Developer Mode > on, then restart it.
6. Choose the Platewise scheme and your iPhone at the top, then press Run.
7. The first time, on the iPhone: Settings > General > VPN & Device Management > your Apple Account > Trust.
8. Watch: turn on Developer Mode there too (Settings > Privacy & Security), and keep it unlocked and near the iPhone. Check it appears under your iPhone in Xcode > Window > Devices and Simulators. The Watch app installs with the iPhone app; if not, open the Watch app on the iPhone, find Platewise and tap Install.

With a free account the app stops opening after 7 days. Press Run again to renew it. Do not delete the app: your workouts stay on the phone. Make a backup now and then in Settings.

## Bring data over from the web app

Web app: Settings > Back up. Save the file to iCloud Drive or AirDrop it. iPhone app: Restore a backup, on the first screen or in Settings.

## Bring data over from Strong or Hevy

Export a CSV in that app, save it to Files, then in Platewise: Settings > import. You see what will be added first, and can undo it.

## Build and test on your Mac

In Terminal, from this folder:

- `tools/mac-check.sh` runs the logic tests, then builds the iPhone, widget and Watch apps for the simulator. A few minutes. No Apple account or phone needed.
- `tools/mac-check.sh screens` also runs the screen tests and saves pictures of the screens. It takes much longer, up to most of an hour.
- `tools/mac-check.sh screens ScreenshotTests/testNewSettingsLight` runs one screen test.

Results go to `build/mac-check/`: `screenshots/`, `watch/` and a log for each step. It needs Xcode 16 or later with the iOS and watchOS components (step 3 above).

GitHub also does this on every pull request (`.github/workflows/build.yml`), so a change is built and tested before it is merged, even when your Mac is asleep. A pull request that only touches documents, `stubs/` or `tools/` is skipped. It is free while the repository is public and the workflow uses a standard runner. If the repository is made private, the same Mac minutes are billed.

## Layout

- `PlatewiseKit` data, rules, storage. Tests: `cd PlatewiseKit && swift test`
- `App` iPhone screens, `Watch` Watch app, `Widgets` Lock Screen timer, `Shared` used by both the app and the widget
- `project.yml` recreates the Xcode project with XcodeGen, only needed after adding files
- Exercise steps: the words are in `PlatewiseKit/Sources/PlatewiseKit/Resources/howto.json`, the drawings in `movements.json` next to it
- `docs/DEVICE_TESTS.md` what to try on real devices
