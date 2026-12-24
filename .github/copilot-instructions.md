# Copilot Instructions

## Build and test

- Build the app from the repo root with `xcodebuild -project Eyeballs.xcodeproj -scheme Eyeballs build`
- Run the full test plan with `xcodebuild -project Eyeballs.xcodeproj -scheme Eyeballs -testPlan Eyeballs test`
- Run a single test file with `xcodebuild -project Eyeballs.xcodeproj -scheme Eyeballs -testPlan Eyeballs test -only-testing:EyeballsTests/TimerManagerTests`
- Tests use Apple's Swift Testing framework (`import Testing`), not XCTest

## High-level architecture

- Eyeballs is a macOS menu bar app built with SwiftUI, AppKit, Combine, Foundation, UserNotifications, ServiceManagement, and IOKit; it has no third-party dependencies
- `EyeballsApp` is the composition root. It creates the shared `TimerManager`, `LaunchAtLoginManager`, and `ReleaseCheckManager`, passes them to `StatusItemController`, and starts automatic update checks unless the app is hosting tests
- `TimerManager` owns the app's runtime behavior: activating and deactivating sleep prevention, switching between timed and indefinite modes, driving the countdown timer, scheduling the one-minute expiry notification, and cleaning up on app termination
- `CountdownState` is intentionally separate from `TimerManager` so only the menu bar title and the active status item update every second; keep ticking display state there instead of on `TimerManager`
- `StatusItemController` is the AppKit UI. It owns the `NSStatusItem`, builds the timer menu (left-click) and settings menu (right-click), observes the managers with Combine, and routes user actions back into them
- `EyeballsMenuContent` (in `EyeballsMenu.swift`) holds menu logic without UI: minute/hour presets, dynamic `Until` choices at 30-minute boundaries through midnight, status text, and icon choice
- `ReleaseCheckManager` checks GitHub for new releases, manually or about once a day. `GitHubReleaseChecker` makes the request and accepts only this repo's release pages
- `SleepManaging` isolates the IOKit assertion layer. `SleepManager` is the real implementation and `MockSleepManager` is the test double used by `TimerManagerTests`
- `NotificationScheduling` isolates UserNotifications in the same way; `MockNotificationScheduler` is the test double
- `LaunchAtLoginManager` is a thin `SMAppService` wrapper used only for the Launch at Login toggle in the menu

## Key conventions

- Keep `SleepManaging` injected into `TimerManager`; the default initializer can supply `SleepManager`, but call sites and tests should rely on the protocol for determinism
- State flows one way: `TimerManager` publishes state, `StatusItemController` observes it, and menu actions call methods back on the manager
- Countdown timers must be added to the main run loop in `.common` mode so they continue firing while the menu is being tracked
- Sleep prevention must always be released on deactivation and in teardown paths; `TimerManager` also listens for `NSApplication.willTerminateNotification` to ensure cleanup
- The menu bar's remaining-time preference is stored in `UserDefaults`; read and toggle it through `EyeballsMenuContent` instead of using the key directly
- Request notification permission only when a timed session will schedule a warning, never at launch
- Tests must not reach the network; inject a `ReleaseFetching` mock into `GitHubReleaseChecker`
- `AppIcon.icon` sits next to `Assets.xcassets` in `Eyeballs/`, not inside the asset catalog
