# Platewise for iPhone and Apple Watch: shared brief
Native SwiftUI (iOS 17+, watchOS 10+, Swift 5 language mode), personal use, no accounts, no server, no third-party packages. It must build in Xcode 16 to 27. The web app in /home/claude/app is the reference for behaviour and wording (screenshots in /home/claude/shots/*.png); make this feel like a real iPhone app rather than a copy of a web page.

## Structure
- `PlatewiseKit/` Swift package: models, `AppModel` (all state and every change), `WorkoutLogic`, `RoutineLogic`, `Coach` (rules), helpers. Compiled and tested on Linux. UI code never does its own logic or saving: call AppModel. If something is missing, report it, don't work around it.
- `App/` iPhone app. `App/Support/Theme.swift` and `Components.swift` hold the design kit. `App/Screens/` screens.
- `Shared/` files in both the app and the widget extension (Live Activity attributes). `Widgets/` Live Activity. `Watch/` Watch app.
- `project.yml` generates `Platewise.xcodeproj` with XcodeGen. Folders are globbed, so new files need no project change.

## Rules
- Own only the files you are given. No commits.
- Checking: nobody has Xcode here. `tools/check.sh` type-checks App, Widgets and Watch on Linux against `stubs/` (hand-written declarations of the Apple APIs we use). If an API you need is missing from the stubs, add its real, exact signature with availability no later than iOS 17 / watchOS 10. Never bend a stub to make wrong code compile, never invent API. If unsure an API exists or how it is spelled, check Apple's documentation on the web or use a plainer one you are sure of. This code will be compiled for the first time on the user's Mac: prefer boring, well-known SwiftUI. Break up big `body`s (small subviews, explicit types) so the real compiler never times out.
- State: `@Environment(AppModel.self) private var model`. Views are value types with small `@State`. No Combine, no UIKit unless needed.
- Weights: kg inside; show with `weightText(kg, model.unit)`, enter in display units with `fromKg`/`toKg`, steps from `weightStep`.
- Design: system font. Titles and big numbers use `.font(.plate(...))` (expanded width, heavy). White/black system background, one coloured band per screen at most in the accent colour (`Theme.accent`), the drawn loaded barbell is the signature. Lists are plain rows. Native navigation, sheets, swipe actions, context menus, haptics (`.sensoryFeedback`). No all-caps labels, no emoji, no gradients, no shadows.
- Copy: sentence case, plain verbs, second person, short. Words are routine, workout, exercise, set. Never "coach" or "plan". No guilt, no streaks. Not medical advice.
- Accessibility: Dynamic Type up to accessibility sizes (ViewThatFits or vertical layouts), VoiceOver labels that read as sentences, 44 pt targets, status never by colour alone, Reduce Motion respected.
- Dark mode everywhere.
- Report in under 200 words: what works, what you are unsure will compile or behave on a real device, what you want changed elsewhere.

## Round 2 (five people at once)
- `AppModel.swift`, `PhoneServices.swift`, `WatchLink`, `Watch/**`: owned by the live-link agent only. Everyone else adds to the package through new files (extensions, new types) with their own tests in new test files.
- `project.yml`, `stubs/**`, `App/PlatewiseApp.swift`: shared. Make the smallest edit, re-read right before editing, never reformat. Regenerate the project with `USER=dev LOGNAME=dev /home/claude/swift/xg/.build/release/xcodegen generate` only at the very end of your work if you added files (it is safe to repeat).
- Package build and tests: `cd PlatewiseKit && swift build|test --scratch-path /tmp/kit-<yourname>` (own scratch folder; put /home/claude/swift/usr/bin on PATH). Someone else's half-written file may break your build for a minute: wait and retry, don't fix their file. The machine has 2 cores: use `--filter` for your own tests.
- Existing saved data and web backups must keep loading: new stored fields are optional.
- Nothing may need a paid Apple account, a server or a third-party package.
- Every new API must exist in the minimum OS or sit behind `if #available`. No Xcode has compiled this yet, so plain and well-documented beats clever.
