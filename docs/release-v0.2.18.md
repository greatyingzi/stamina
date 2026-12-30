# Stamina v0.2.18 — Quit from Settings actually quits

Patch after v0.2.17. Helper wire v4 unchanged; no helper reinstall needed.

## Fix

- The **Quit Stamina** button on the Settings → About page ran in the transient settings UI process (`--ui-helper settings`). It called `NSApp.terminate(nil)` there, which only closed that UI process: the menu-bar main process stayed alive, kept its charge lease and kept holding the charge limit (e.g. paused at 85–90%) with no visible window to explain why.
- The button now sends `UIBridge.send("quit")` to the main process before terminating the UI process — the same path the popover's quit already used. The main process exits, the helper invalidates the lease, and charging returns to normal.

## Verification

- `swift build` + `--selftest`: ALL SELF-TESTS PASSED.
- Installed 0.2.18 to `/Applications`, launched it (battery at 98%, charge limit re-applied → `pmset` shows *not charging*), opened Settings → About, clicked **Quit Stamina**:
  - main process exited (only `StaminaHelper` remained),
  - helper log: `lid released last lease → ok`, `charge invalidated -> discharging off, charging allowed`,
  - `pmset -g batt` returned to `charging` at 98%.

## Zip

- `Stamina-0.2.18.zip` (675,249 bytes)
- SHA-256: `975a05eec319856d4c589790e96ca88a51e6b2b93dc972eb402e81ad1029a7fb`
