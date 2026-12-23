# Platewise for iPhone and Apple Watch

Make routines, log sets, see the bar loaded for you. Native SwiftUI. No account, no server.

## Put it on your iPhone (free Apple account)

1. Open `Platewise.xcodeproj` in Xcode 16 or later.
2. Xcode > Settings > Accounts: add your Apple Account if it is not there.
3. Click the blue Platewise project, then for each of the three targets (Platewise, PlatewiseWidgets, PlatewiseWatch): Signing & Capabilities > Team > your name (Personal Team).
   If Xcode says the bundle identifier is taken, change `BUNDLE_PREFIX` in `Config.xcconfig` to something of your own.
4. Connect the iPhone by cable, unlock it and tap Trust. On the iPhone: Settings > Privacy & Security > Developer Mode > on, then restart it.
5. Choose the Platewise scheme and your iPhone at the top, then press Run.
6. The first time, on the iPhone: Settings > General > VPN & Device Management > your Apple Account > Trust.
7. Watch: turn on Developer Mode there too (Settings > Privacy & Security). The Watch app installs with the iPhone app; if not, open the Watch app on the iPhone, find Platewise and tap Install.

With a free account the app stops opening after 7 days. Press Run again to renew it. Do not delete the app: your workouts stay on the phone. Make a backup now and then in Settings.

## Bring data over from the web app

Web app: Settings > Back up. Save the file to iCloud Drive or AirDrop it. iPhone app: Restore a backup, on the first screen or in Settings.

## Layout

- `PlatewiseKit` data, rules, storage. Tests: `cd PlatewiseKit && swift test`
- `App` iPhone screens, `Watch` Watch app, `Widgets` Lock Screen timer, `Shared` used by both the app and the widget
- `project.yml` recreates the Xcode project with XcodeGen, only needed after adding files
- `docs/DEVICE_TESTS.md` what to try on real devices
