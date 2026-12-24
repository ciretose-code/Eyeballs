# Eyeballs

[![Tests](https://github.com/ciretose-code/Eyeballs/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/ciretose-code/Eyeballs/actions/workflows/test.yml)
[![Release](https://img.shields.io/github/v/release/ciretose-code/Eyeballs)](https://github.com/ciretose-code/Eyeballs/releases/latest)
![macOS 26+](https://img.shields.io/badge/macOS-26%2B-blue)
[![License](https://img.shields.io/github/license/ciretose-code/Eyeballs)](LICENSE)

A lightweight macOS menu bar app that prevents your display from sleeping.

**[ciretose.com/eyeballs](https://ciretose.com/eyeballs/)**

## What it does

Eyeballs sits in your menu bar and uses an IOKit power assertion to keep your display awake for a chosen duration. Click the icon to set a timer — by minutes (5–50), hours (1–24), until a specific half-hour mark up to midnight, or indefinitely. While active, the icon changes from a half-closed eye to an open one and the remaining time is shown in the menu bar. You can add more time while a timer is already running, or deactivate it at any time. If you allow notifications, Eyeballs warns you one minute before a timer ends.

Right-click (or Control-click) the icon for settings:

- **Show Remaining Time in Menu Bar** — on by default
- **Launch at Login**
- **Check for Updates…** — checks GitHub for a newer release
- **Automatically Check for Updates** — about once a day, on by default; Eyeballs never downloads or installs updates itself

## Installing

Download the notarized DMG from the [latest release](https://github.com/ciretose-code/Eyeballs/releases/latest) and drag Eyeballs to Applications.

Each release also includes `SHA256SUMS` and a [minisign](https://jedisct1.github.io/minisign/) signature, `SHA256SUMS.minisig`, for verifying the download. The public key is at [ciretose.com/ciretose.pub](https://ciretose.com/ciretose.pub).

## Requirements

- macOS 26 Tahoe or later
- Xcode 26 or later (to build from source)

## Building from source

```bash
# Clone the repo
git clone https://github.com/ciretose-code/Eyeballs.git
cd Eyeballs
cp Config/Local.xcconfig.template Config/Local.xcconfig
# Set DEVELOPMENT_TEAM in Config/Local.xcconfig to your Apple Team ID

# Build
xcodebuild -project Eyeballs.xcodeproj -scheme Eyeballs build

# Run tests
xcodebuild -project Eyeballs.xcodeproj -scheme Eyeballs -testPlan Eyeballs test
```

`Config/Local.xcconfig` is gitignored so Team IDs stay out of the repo. Open `Eyeballs.xcodeproj` in Xcode to build and run directly.

## Releasing

Releases use the shared osxr toolkit, configured by `osxr.json`. In Claude Code, run `/osxr:release`, or run the toolkit's `release.sh` from the repo root on an up-to-date `main`. By default it does a dry run that only builds and signs the DMG; `--apply` also notarizes it and publishes the GitHub release. Signing keys live in `~/.config/osxr/`, never in the repo.

## Architecture

| Component | Role |
|---|---|
| `SleepManager` | Wraps IOKit (`IOPMAssertion`) to prevent display sleep; conforms to `SleepManaging` for testability |
| `TimerManager` | Owns all timer state (`@Published`); handles countdown, add-time-while-running, and indefinite mode |
| `StatusItemController` | Owns the `NSStatusItem`; builds the timer (left-click) and settings (right-click) menus; observes the managers and updates the icon and remaining time |
| `EyeballsMenuContent` | Menu logic without UI: time options, "Until" times, status text, and icon choice (`eye` / `eye.half.closed`) |
| `ReleaseCheckManager` | Checks GitHub for new releases, manually or about once a day, and offers to open the release page |
| `EyeballsApp` | Entry point; creates the managers and the `StatusItemController` |
| `LaunchAtLoginManager` | Wraps `SMAppService` to register/unregister the app as a login item |

No external dependencies — only Apple frameworks (SwiftUI, AppKit, Combine, IOKit, UserNotifications, and ServiceManagement).

## License

See [LICENSE](LICENSE).