# Stamina v0.2.11 — External Only, auto-discharge, transient UI

The largest functional release since the unified app. Still small and ad-hoc signed; no telemetry, accounts or network access.

## Highlights

- **External Only** (default **OFF**): with the lid open and an external display connected, the built-in display is soft-disconnected via the private SkyLight API; the external display remains the desktop. Reconnects on external-display disconnect, toggle off, quit/crash (a small guardian process). No new TCC permission; availability-checked at runtime. Tested with Viture glasses on an M2 Air (macOS 15.6.1).
- **Charging 85/80 becomes a real band**: stop at 85%, resume below 80%; if enabled above 85% on AC, inhibit charging and force-discharge through CH0I down to 85% first. Closing/disabling/quit/crash restores normal charging. Still simple: no auto-discharge switch, top-up, calibration, heat, time/place rules.
- **UI in a transient helper process**: popover and Settings (and their SwiftUI/GPU memory) run in child processes. The menu-bar process stays around 12 MB while they are open; closing the windows exits the child, so the UI memory is released instead of lingering in the main process.
- **Lower idle traffic**: screen-config + sleep/wake notifications for External Only with a 30 s fallback (was 2 s); Charging polls every 60 s; Fans polls every 5 s only while a UI child is open.
- **Fixes**: Settings-window cleanup, popover close handling, child-process cleanup on parent exit.

## Important: helper wire version 4

The release bundle includes a new helper (wire version 4) with the CH0I discharge call. Existing installs need **Settings → General → Install helper…** (one admin approval) after updating. Awake keeps working with an old helper; Charging/Fans show "Helper update needed" until v4 is installed.

## Charge limit conflicts

Use one charge controller. Turn off **Optimized Battery Charging** (confirmed on macOS 15.6.1 it was holding a full Mac at 80%), any macOS 26.4+ native charge limit, AlDente and BatFi when using Stamina's Charging module. The dumps and logs now include charge state transitions and the reason for discharge.

## Verification

- `--selftest` all pass; release version 0.2.11, helper v4; zip 625 KB, installed app 1.2 MB (stripped main 780 KB, helper 171 KB).
- Real M2 Air: External Only test (Viture as external display) worked; 100→85 forced discharge, 85 holding, natural drift to 80, 80→85 recharge (after disabling Optimized Battery Charging), hold at 85 for >1.5 h.
- UI child process: main footprint ~11.9–12.1 MB with popover/Settings open; child count goes to zero on close.
- Asset SHA-256: `21e6ca0d548c87fac8d54085bd76b616b3e4d5d8c3670b1b6b6d15231e7291f9`

## Known limits

- External Only is a private display API, tested on the M2 Air and symbol-checked on M1 Pro/macOS 26.7.5; other models are unverified. It is off by default.
- Charge auto-discharge requires CH0I; Macs without it inhibit charging but cannot lower an already-full battery.
- Ad-hoc signed, not notarised; no auto-update.
- Tray module is still a design/archive, not part of this release.

## Install

~~~sh
brew update
brew upgrade --cask stamina
# or brew install --cask greatyingzi/tap/stamina
~~~

If Gatekeeper complains: `xattr -dr com.apple.quarantine /Applications/Stamina.app`.

## Links

- Repo: https://github.com/greatyingzi/stamina
- X / Twitter: https://x.com/greatYiTin
- Ko-fi: https://ko-fi.com/yingzi62662
- Previous release: v0.2.4
