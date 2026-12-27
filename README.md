# Decaf

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-macOS%2013%2B-lightgrey.svg)](#requirements)

**Screen off is fine. Sleep is not.**

Decaf is a small open-source macOS menu bar app that keeps the Mac awake while letting the display do whatever macOS normally does — dim, sleep, lock, run the screen saver. It is “Caffeine, minus the screen-must-stay-on part”, with one switch to get classic Caffeine behaviour back.

![Decaf popover](docs/app-preview/menu-active-timed.png)

*Working popover preview, rendered directly from the SwiftUI views.*

## What it does

- **Keeps the Mac from idle sleep** with a `PreventUserIdleSystemSleep` IOPMAssertion.
- **Lets the display sleep by default** — no display assertion is held, so display sleep, screen saver and lock screen follow macOS settings. Turn “Let the display sleep” off for classic Caffeine mode (adds `PreventUserIdleDisplaySleep`).
- **Keeps awake with the lid closed.** A tiny root helper holds `pmset -a disablesleep 1` only while a session is active and “Keep awake with the lid closed” is on. The lid helper covers both AC and battery. It never locks the screen, turns the display off/on, or changes display settings.
- **Never changes display or lock state itself.** There are no Lock Screen / Display Off buttons; macOS owns those.
- **Durations**: 10m, 30m, 1h, 2h, 4h, 8h, ∞. Click any chip to start or restart a session. Optional countdown in the menu bar.
- **Start at login + start a session on launch** (both on by default).
- **Low-battery stop**: stops at 20% by default, only on battery and while not charging. Threshold 5–80%.
- **Right-click menu** with session start/stop, durations, display-sleep and lid toggles, Settings, About, Quit.
- No telemetry, no accounts, no network access. MIT licensed.

## Defaults (v0.1)

| Setting | Default |
|---|---|
| Launch Decaf at login | ON |
| Start a session when Decaf launches | ON |
| Default duration | ∞ (Indefinite) |
| Show remaining time in the menu bar | ON |
| Let the display sleep | ON |
| Keep awake with the lid closed | ON |
| Stop when the battery is low | ON, 20% |

These are the “personal configuration” defaults: after login, Decaf automatically starts an indefinite session, lets the display sleep/lock normally, and keeps the Mac awake even when the lid is closed.

## Why a lid helper?

User-level IOPMAssertions are not enough for clamshell sleep:

- `PreventUserIdleSystemSleep` only prevents *idle* sleep. Apple's IOKit header explicitly says the system may still sleep for lid close.
- `PreventSystemSleep` is a deprecated user-level fallback and is AC-only.
- The reliable way to keep a MacBook awake with the lid closed on both AC and battery is the machine-wide `pmset -a disablesleep 1` flag. Writing that needs root.

Decaf therefore ships a small helper daemon:

- `DecafHelper` runs as root from /Library/LaunchDaemons/com.greatyingzi.decaf.helper.plist and only executes `/usr/bin/pmset -a disablesleep 1|0`.
- The app holds a lease over XPC. Last lease released / app crash / connection loss → helper sets the flag to 0.
- A small journal at `/Library/Application Support/Decaf/lid-awake.pending` makes helper crashes and reboots self-heal: the helper restores 0 at startup if the journal exists.
- Install the helper once with an administrator password: **Settings → Behavior → Install lid helper…** (or run the bundled script below).
- If the helper is not installed/running, the app still prevents idle sleep. On AC it also holds `PreventSystemSleep` as a fallback; on battery lid-close will still sleep and the UI shows “Lid helper is not running”.

## Requirements

- macOS 13 Ventura or newer (built/tested on macOS 26.7.5, arm64).
- For the lid helper: one administrator approval. No Developer ID or notarisation is required (v0.1 is ad-hoc signed).

## Install

### Homebrew

```sh
brew tap greatyingzi/tap
brew install --cask decaf
```

### Release zip

1. Download `Decaf-0.1.1.zip` from the [latest release](https://github.com/greatyingzi/decaf/releases/latest).
2. Unzip `Decaf.app` into /Applications.
3. Remove quarantine if Gatekeeper complains (ad-hoc signed, not notarised):
   ```sh
   xattr -dr com.apple.quarantine /Applications/Decaf.app
   ```
4. Open Decaf. It is a menu bar-only app (no Dock icon).
5. Settings → Behavior → **Install lid helper…**, enter the administrator password once.

### Build from source

```sh
git clone https://github.com/greatyingzi/decaf.git
cd decaf
./scripts/bundle.sh              # swift build -c release + assemble + ad-hoc sign
cp -R dist/Decaf.app /Applications/
xattr -dr com.apple.quarantine /Applications/Decaf.app
open -a /Applications/Decaf.app
```

The repo requires only the Swift command-line toolchain (no Xcode project).

### Lid helper without the UI

```sh
sudo /Applications/Decaf.app/Contents/Resources/install-helper.sh
```

The script writes the LaunchDaemon plist, bootstraps/kickstarts the helper, and clears any stale `SleepDisabled` flag left over from an earlier setup. It prints `DECAF_HELPER_INSTALLED` on success.

### Uninstall

```sh
# quit Decaf first, then:
launchctl bootout gui/$(id -u)/com.greatyingzi.decaf.login 2>/dev/null || true
rm -f ~/Library/LaunchAgents/com.greatyingzi.decaf.login.plist
sudo launchctl bootout system/com.greatyingzi.decaf.helper 2>/dev/null || true
sudo rm -f /Library/LaunchDaemons/com.greatyingzi.decaf.helper.plist
sudo rm -rf "/Library/Application Support/Decaf"
rm -rf /Applications/Decaf.app
```

## Using it

- **Left click** the menu bar cup → popover: state card (Start/Stop), seven duration chips, display-sleep switch, lid-awake switch, footer hint and Quit.
- **Right click** → Start/Stop; durations submenu; Let the Display Sleep; Keep Awake With Lid Closed; Settings; About; Quit.
- Menu bar icon: outline cup = idle, filled cup = session active. With “Show remaining time” on, a timer like `1h 58m` (or `∞`) appears next to it.
- Settings has three tabs: **General** (startup, launch at login, default duration), **Behavior** (display, lid, helper status/install, battery, notes), **About**.

### URL scheme & CLI

```sh
open 'decaf://start?duration=30m'
open 'decaf://stop'
open 'decaf://toggle'
open 'decaf://settings?tab=behavior'
open 'decaf://display?value=off'   # classic Caffeine mode
open 'decaf://lid?value=on'
open 'decaf://install-helper'
open 'decaf://quit'

# the same binary can translate CLI commands to the URL scheme:
/Applications/Decaf.app/Contents/MacOS/Decaf --command start:1h
```

Diagnostics / self-tests:

```sh
/Applications/Decaf.app/Contents/MacOS/Decaf --diagnose
/Applications/Decaf.app/Contents/MacOS/Decaf --selftest
/Applications/Decaf.app/Contents/MacOS/Decaf --render-preview /tmp/decaf-previews
```

## How it decides what to do

| Session | Let display sleep | Lid awake | Assertions / mechanism |
|---|---|---|---|
| off | any | any | none; helper has no lease; disablesleep=0 |
| on | ON | ON | PreventUserIdleSystemSleep + PreventSystemSleep + helper lease (disablesleep=1) |
| on | OFF | ON | above + PreventUserIdleDisplaySleep |
| on | ON | OFF | only PreventUserIdleSystemSleep |
| on | OFF | OFF | PreventUserIdleSystemSleep + PreventUserIdleDisplaySleep |

- Only `PreventUserIdleSystemSleep` is held by default — the display can sleep, lock and run the screen saver.
- Manual Sleep from the Apple menu and closing the lid still follow macOS rules unless the lid helper is active; while the helper holds disablesleep=1, system sleep (including manual Sleep) is blocked. Stop the session to let the Mac sleep.
- Quit/crash: IOPM assertions are released with the process; the helper releases its lease when the XPC connection is invalidated; the pending journal heals helper crashes/reboots.
- Settings are stored in `~/Library/Preferences/com.greatyingzi.decaf.plist`.
- Launch at login uses a user LaunchAgent (`~/Library/LaunchAgents/com.greatyingzi.decaf.login.plist`) because `SMAppService.mainApp` returned `.notFound` for this ad-hoc-signed build on macOS 26.7.5. A single-instance guard keeps only one Decaf running.

## Limitations (v0.1)

- The lid helper requires one administrator approval; without it, lid-close awake only has the AC-only `PreventSystemSleep` fallback.
- While the lid helper is active, `SleepDisabled=1` also blocks the Apple menu's Sleep. Stop the session first if you want to sleep the Mac.
- No notifications, global hotkey, schedules, triggers, auto-update, or localisation yet.
- Ad-hoc signed, not notarised; first launch may require removing quarantine.
- The lid-helper install is per user and tied to the app location (/Applications); moving Decaf.app requires reinstalling the helper.
- The app itself never calls lock-screen or display-off APIs; lock timing is whatever macOS is configured to do.

## Design & architecture

- [R1 design (approved)](docs/design-v0.1.md)
- [R2 design changes: lid-close awake, no screen/lock control, personal defaults](docs/design-r2.md)
- [Architecture](docs/architecture-v0.1.md)
- [R1 interactive visual mockup (HTML)](docs/ui-mockup.html)
- SwiftUI renders: [idle](docs/app-preview/menu-idle.png) · [timed](docs/app-preview/menu-active-timed.png) · [indefinite](docs/app-preview/menu-active-indefinite.png)

## Development

```sh
swift build                       # builds Decaf + DecafHelper into .build/debug
.build/debug/Decaf --selftest     # default-value, assertion-matrix and policy tests
./scripts/bundle.sh               # dist/Decaf.app (release, ad-hoc signed)
```

- The SwiftUI preview renderer lives in `Sources/Decaf/PreviewRenderer.swift`; it needs no screen and works while the session is locked.
- `DecafHelper` is a separate executable target in `Sources/DecafHelper/`.
- The CLI self-tests replace XCTest because the plain CommandLineTools install here has no XCTest module.

## License

MIT. See [LICENSE](LICENSE).
