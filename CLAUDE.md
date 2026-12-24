# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Eyeballs is a macOS menu bar app (SwiftUI + AppKit) that prevents the display from sleeping. No external dependencies — pure Foundation, SwiftUI, AppKit, and IOKit.

## Building and Testing

Use Xcode or `xcodebuild` from the repo root:

```bash
# Build
xcodebuild -project Eyeballs.xcodeproj -scheme Eyeballs build

# Run all tests
xcodebuild -project Eyeballs.xcodeproj -scheme Eyeballs -testPlan Eyeballs test

# Run a single test file
xcodebuild -project Eyeballs.xcodeproj -scheme Eyeballs -testPlan Eyeballs test -only-testing:EyeballsTests/TimerManagerTests
```

The test suite uses Apple's native Swift Testing framework (not XCTest).

## Architecture

`EyeballsApp` is the entry point. It creates the managers and passes them to `StatusItemController`:

- **`SleepManaging` protocol** — abstraction over IOKit sleep prevention; `SleepManager` is the real implementation, `MockSleepManager` is the test double
- **`TimerManager`** — owns all timer state (`@Published`); accepts `SleepManaging` and `NotificationScheduling` dependencies; handles countdown, add-time-while-running, indefinite mode, and the 1-minute expiry warning
- **`StatusItemController`** — AppKit UI; owns the `NSStatusItem`, builds the timer menu (left-click) and settings menu (right-click), and observes the managers with Combine
- **`EyeballsMenuContent`** (in `EyeballsMenu.swift`) — menu logic without UI: time options, "Until" times, status text, and icon choice (`eye` when active, `eye.half.closed` when not)
- **`ReleaseCheckManager`** — checks GitHub for new releases, manually or about once a day; `GitHubReleaseChecker` does the request and accepts only this repo's release pages
- **`LaunchAtLoginManager`** — wraps `SMAppService`; toggled from the settings menu

## Key Conventions

- Inject `SleepManaging` and `NotificationScheduling` into `TimerManager`, and `ReleaseFetching` into `GitHubReleaseChecker` — keeps unit tests fast, deterministic, and off the network.
- Timer state flows one way: `TimerManager` publishes state → `StatusItemController` updates the icon and menus. Menu actions call methods on `TimerManager`.
- Request notification permission only when a timed session will schedule a warning, never at launch.
- Tests run inside the real app, so `EyeballsApp` skips automatic update checks while hosting tests.
- The Xcode project lists files explicitly; new Swift files must be added to `project.pbxproj`.
- Releases use the shared osxr toolkit (`osxr.json`, `/osxr:release`).
- Sleep prevention uses `IOPMAssertion` (`kIOPMAssertionTypePreventUserIdleDisplaySleep`). Assertions are released on deactivation and in `deinit`.
- `AppIcon.icon` lives as a sibling to `Assets.xcassets`, not inside it.
