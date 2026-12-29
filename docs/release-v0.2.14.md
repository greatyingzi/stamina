# Stamina v0.2.14 — live settings UI sync + rounded popover

Patch release after v0.2.13. Helper wire v4 unchanged.

## Fixes

- **Settings / popover UI never refreshed after v0.2.13 bridge fix.** The `--ui-helper` process was started inside a never-returning `Task { @MainActor in UIFrontend.run(...) }`; the main-actor executor stayed occupied, so the notification callback's `Task { @MainActor in reloadSnapshot() }` never ran. The snapshot file changed, but the visible UI kept the snapshot from launch.
  - `main.swift` now runs the UI helper loop the same way as the main app: `MainActor.assumeIsolated { UIFrontend.run(...) }` and then `exit(0)`.
  - Added a 0.2 s snapshot-file poll in `UIFrontend` that compares raw data and applies only when the snapshot changed, as a fallback to the restored `ui-state` notification path.
  - Verified on the company Mac: after `fan auto` / `fan 3000` the settings page reads Auto / Manual (AX text + snapshot + SMC readback all change), and the mirror logs state notifications again.
- **Popover outer corners were square.** The borderless `NSPanel` now clips with a 16 pt continuous rounded rectangle (SwiftUI `clipShape` + hosting-view layer `cornerRadius` / `masksToBounds`, clear layer background so the corners are transparent and the shadow follows them).
- Snapshot read split into `readSnapshotData()` for the change detector; the reflective timer is invalidated when the settings window closes.

## Verification

- `swift build` + `.build/debug/Stamina --selftest`: ALL SELF-TESTS PASSED (including the v0.2.13 UI bridge round-trip checks).
- Debug preview render: `popover-fans.png` now has clipped rounded outer corners (checked against the previous render).
- Company Mac (M2 Air, macOS 15.6.1): Stamina 0.2.14 running, helper v4 running; a transition monitor around Auto↔Manual switch saw only consistent snapshots: `Auto, forced=false` → `Manual, forced=true`, no mixed state; SMC readback matches the snapshot.
- Uncovered: the user's separate "set state vs working state" report (other than the fixed stale-mirror case) was not reproducible on the Fans page; pending a specific screen/field.

## Upgrade

Helper v4 unchanged. Replace Stamina.app; quit and relaunch the app so the old UI helper is gone.

- Zip: `Stamina-0.2.14.zip` (644112 bytes)
- SHA-256: `43e508e048eb375cd6937cfea0fc2c59c3582770adc627e9767eb1ab2248e46c`

## Links

- Repo: https://github.com/greatyingzi/stamina
- Previous release: v0.2.13
