# Stamina v0.2.2 — resource trim

A small follow-up to v0.2.1. No behavior or visual-language changes beyond a flatter app icon; the goal was to make the already-small app smaller at rest and on disk.

## What changed

- **Flat two-tone app icon**: same S-ribbon mark and Volt & Ink identity, but the large gradient/glow background was replaced by one solid forest color. The 1024px PNG dropped from 946 KB to 95 KB; AppIcon.icns from 1.4 MB to 288 KB.
- **Preview/test code is debug-only** (#if DEBUG): PreviewRenderer, PreviewHelperClient, SelfTests and the --render-preview / --render-app-icon / --selftest branches are compiled out of release. Release binaries still support --diagnose and --version; release --selftest prints a debug-only message.
- **Strip local symbols** in bundle.sh with strip -x before signing. Main binary 1.5 MB → 623 KB; helper 216 KB → 154 KB.
- **Lazy popover**: the SwiftUI popover tree (NSHostingController) is created on first open and released in popoverDidClose; an idle menu-bar app no longer holds the whole panel tree. The contentSize still uses the shared layout tokens.
- **Settings window releases its NSHostingView on close** (NSWindowDelegate windowWillClose → window = nil); next open rebuilds it.
- Tried -Osize: no size gain over the normal release build; not used.

## Numbers (measured on this Mac, 2026-12-27)

| | v0.2.1 | v0.2.2 |
|---|---:|---:|
| Release zip | 1.9 MB | **545 KB** |
| Installed app | 3.1 MB | **1.1 MB** |
| Main binary | 1.5 MB | **623 KB** |
| Shared helper | 216 KB | **154 KB** |
| App icon (icns) | 1.4 MB | **288 KB** |

Runtime (idle, 16 s after relaunch, popover closed): app RSS **39.8 MB**, own physical footprint **10.8 MB**; previous v0.2.1 measurement was 41.9 MB RSS / 11.5 MB footprint (measurement noise included; the lazy panel/settings release is the actual architectural saving). Helper RSS **12.1 MB**. Idle CPU 0.0%. The rest of the app RSS is shared SwiftUI/AppKit system frameworks, not app-owned buffers.

## Verification

- swift build debug passes; --selftest passes (debug build; preview/test code is excluded from release).
- Release bundle codesign verifies after strip.
- Installed Stamina 0.2.2 runs with helper wire 3; --version prints Stamina 0.2.2.
- Stripped helper --smc-probe reads bfF0=02, bfD0=85, bfE0=80 and the fan table; charge is holding and SleepDisabled=1 on AC.
- Release --selftest prints the debug-only message.
- 10 previews re-rendered for version 0.2.2 with the new footprint strings.
- Asset SHA-256: 0fe746c165b06b8c8bb837c27d6a10b74fa50bf82a101dc9391df52254f246ca

## Install / upgrade

~~~sh
brew update
brew upgrade --cask stamina
# or: brew install --cask greatyingzi/tap/stamina
~~~

The app is ad-hoc signed, not notarised. If Gatekeeper blocks the first launch:
~~~sh
xattr -dr com.apple.quarantine /Applications/Stamina.app
~~~

## What further reduction would cost

- **Package:** near the practical floor with the current SwiftUI app. The remaining big item is the 288 KB icns; it can be shrunk by omitting the 1024px image (losing crispness at large sizes) or by PNG quantization. A C/Objective-C rewrite of the 154 KB helper could save another ~100 KB on disk and a few MB of runtime memory, at the cost of an XPC rewrite.
- **Runtime memory:** genuinely lower idle RSS (e.g. toward the mid-20s MB) would require replacing the SwiftUI popover/settings with native AppKit views or removing the SwiftUI runtime from the app; the helper could go from ~12 MB to a few MB as a C daemon. Both are larger rewrites than this trim and would need their own visual/functional QA. The current app’s own physical footprint is already ~10.8 MB.

## Known limits

- Actual click-through memory measurements of open→close popover/settings were not captured because the screen was locked; the lazy/release code paths are compiled and installed, and idle numbers above were measured with popover closed.
- Feature limitations from v0.2.1 still apply: physical lid-close, low-battery auto-stop, timed expiry, AlDente single-controller rule, firmware-managed drain above the upper limit, ad-hoc signing/no auto-update.

## Links

- Repo: https://github.com/greatyingzi/stamina
- Previous release: v0.2.1
- UI design docs: docs/ui-redesign/
