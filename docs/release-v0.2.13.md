# Stamina v0.2.13 — UI command bridge fix (settings / fan controls)

Patch release after v0.2.12. Helper wire v4 unchanged.

## Root cause

- `UIBridge.send` serialized only the args dictionary (`JSONSerialization.data(withJSONObject: args)`), while `UIBridge.command(from:)` decoded `{"name": ..., "args": ...}`. Decoding therefore always returned nil and every command from the transient popover / settings UI helper was silently dropped.
- Symptoms: the popover gear called `ui.open-settings` and then terminated the popover; main never received the command, so no settings window appeared. Fans Set RPM / Auto / Manual, sliders and other UI controls also did nothing (snapshot stayed unchanged; helper log showed no `setFanMode`).
- Present since v0.2.7 (transient UI helper split). v0.2.4 settings lived in the main process and worked.

## Fix

- `UIBridge` now builds `{"name": <command>, "args": <args>}` via `commandPayload(_:_:)`; `send` uses it.
- Regression self-tests round-trip `fans.applyManualTarget` with an Int arg and `ui.open-settings` with a module string.
- Version bump to 0.2.13 (bundle script default + fallback).

## Verification

- Selftests: ALL SELF-TESTS PASSED, including both new bridge round-trip checks.
- Installed 0.2.13 on the company Mac (M2 Air, macOS 15.6.1); helper v4 running, login agent intact.
- Real UI click on `Set RPM` after the fix: UI helper emitted `fans.applyManualTarget`; helper log `setFanMode(manual, 7199) -> ok`; snapshot `modeManual: true`, fan `forced: true`, current ≈7193 rpm. Restored with `stamina://fan?value=auto`: `setFanMode(auto, 0) -> ok`, snapshot `modeManual: false`, fan 0 rpm / `Mode: auto`.
- Popover gear path: clicked the status item → popover; AX-pressed the Settings gear → new `--ui-helper settings awake` process and `UI command ui.open-settings args=["module": "awake"]` in the log.
- Uncovered: every settings toggle was not clicked one by one; they share the repaired bridge path.

## Upgrade

Helper v4 is unchanged; replacing Stamina.app is enough (Settings → General → Install helper only if the helper is missing/old).

- Zip: `Stamina-0.2.13.zip` (641,519 bytes)
- SHA-256: `476960940a243144f0a600d429a0deb889e22f22bfc0485b3eb337c1f1d5bea1`

## Links

- Repo: https://github.com/greatyingzi/stamina
- Previous release: v0.2.12
