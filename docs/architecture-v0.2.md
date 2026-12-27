# Stamina v0.2 architecture

> Renamed from Decaf; see architecture-v0.1.md for the single-module history.
> 2026-12-27

## Components

- **Stamina.app** (Swift/SwiftUI + AppKit, LSUIElement): one status item, one popover, one 720×560 settings window.
  - **AppShell**: owns the shared HelperClient, AwakeModule, ChargeModule, FanModule, module/settings selection, helper version state, legacy migration.
  - **AwakeModule** (formerly AppModel): session, durations, display/lid/low-battery settings, IOPM assertions (PreventUserIdleSystemSleep, PreventUserIdleDisplaySleep when Caffeine mode, PreventSystemSleep fallback), lid lease.
  - **ChargeModule**: 85/80 hysteresis (nextAllowed), 15s refresh, helper v2 version gate, charge lease, AC/battery state, AlDente detection.
  - **FanModule**: fan read polling every 3s, Auto/manual target RPM, JSON fan decode, helper v2 gate.
  - **Views**: PopoverRootView (header + module switcher + panel + footer), AwakePanelView, ChargePanelView, FanPanelView; SettingsView (custom sidebar: General/Awake/Charging/Fans/About).
- **StaminaHelper** (root LaunchDaemon, Mach service com.greatyingzi.stamina.helper, label same):
  - XPC protocol StaminaHelperProtocol: version, ping, lid acquire/release, charge acquire/release, setChargingAllowed, readChargingInhibited, readFans, setFanMode; version = 2.
  - LidSleepPolicy (pmset disablesleep 1/0 + pending journal).
  - ChargePolicy (CH0B 0x00/0x02 via AppleSMC, explicit 1-byte size, readback, rollback, pending journal).
  - FanPolicy (FNum, F0Ac, F0Mn, F0Mx, F0Tg, F0Md; manual = FnMd=1 + FnTg floatLE; auto = FnMd=0; readback poll; pending journal).
  - SMCClient: Swift IOKit AppleSMC layer (ported from macfan-rs): 80-byte KeyData buffer, offsets key 0 / dataSize 28 / dataType 32 / command 42 / bytes 48; read/write/keyInfo; flt, fpe2, ui16, ui8 decode.
- **LegacyMigration**: copies Awake prefs from com.greatyingzi.decaf into com.greatyingzi.stamina once; bootouts/removes the old com.greatyingzi.decaf.login LaunchAgent.
- **LoginItemManager**: per-user LaunchAgent com.greatyingzi.stamina.login; SMAppService.mainApp remains .notFound for ad-hoc builds on this OS; legacy login agent cleanup by migration.
- **LidHelperInstaller**: osascript admin prompt → install-helper.sh; script bootouts/removes legacy com.greatyingzi.decaf.helper plist, old /Library/Application Support/Decaf, /Applications/Decaf.app; installs v2 and clears stale SleepDisabled.

## XPC leases and fail-safe

- Lid leases: Set of connection UUIDs per helper process; first acquire enables pmset disablesleep 1; last release or invalidation disables.
- Charge lease: acquire/release per connection; only lease holder may setChargingAllowed. Last release or invalidation calls setAllowed(true). If charge is inhibited, helper writes charge-limit.pending before the SMC write; helper startup restores allowed=true and removes it.
- Fan ownership: setFanMode(manual) adds the connection UUID to fanOwners; ignore if failed; last owner releases/invalidate sets Auto; helper startup with fan-manual.pending sets Auto.
- App crash/quit: XPC invalidation triggers helper side releases; assertions release with process; modules reset on addInvalidationHandler and retry.
- Helper restart: launchd KeepAlive restarts; pending journals restore harmless defaults before serving; app retries through 15s/3s timers and popover refresh.
- Helper v1: version XPC missing/old → ChargeModule/FanModule set needsHelper; Awake still works via ping/lid. Popover footer shows "Helper needs update"; settings HelperStatusRow offers Install helper.
- Single instance: main.swift checks NSRunningApplication(withBundleIdentifier: com.greatyingzi.stamina) excluding self; exit(0) if another instance exists.

## Charging decision logic (testable)

ChargeModule.nextAllowed:
- if currently allowed → percent < stop
- if currently inhibited → percent <= resume
Defaults: stop 85, resume 80; stop range 50–95 step 5; resume range 40–(stop−5).
Evaluate only when enabled + helper v2 + charge lease; on battery: allowed=true and status inactiveBattery; new AC connection: allowed=true first (charge to stop). 15s timer; parameters changing triggers evaluate immediately. All SMC writes done in helper; setChargingAllowed(false) writes pending journal; setAllowed(true) clears it.

## Fan decision logic (core)

- All fans get the same target RPM, clamped per fan to [min, max].
- FnMd=1 then FnTg float32 LE bytes; helper polls readback up to 1.5s; failure rolls back to Auto and clears journal.
- Manual ownership tracked per connection; Auto writes FnMd=0 to all; helper polls all forced=false.
- App reads fans via readFans JSON (index,current,min,max,target,forced); refresh every 3s; target RPM range from all fans; setting stored as fans.targetRPM (default 3000).

## Known verification status (updated on this machine)

- Build: swift build passes; selftest passes (Awake assertions/defaults, charge hysteresis, lid journal).
- Preview: docs/app-preview-v2 (ImageRenderer; native Form/Slider replaced by custom StaminaSlider/StaminaSwitch for renderability).
- Live: v0.1.1 helper installed at 14:18; Stamina app 0.2.0 installed at 16:35; old Decaf app removed and old login agent removed; helper v2 install prompt pending at the time of writing; AlDente quit & login item removed. Once helper v2 is approved, verify: CH0B 02/00 readback, fan manual/auto readback, helper log, fail-safe on quit/crash.

## Known limits

- Physical lid-close test; helper restart live test (root); low-battery stop and timed expiry live tests.
- AlDente conflict: AlDente was running during earlier v0.1.1; quit/removed its login item for 0.2 migration. Only one writer on CH0B.
- SleepDisabled=1 blocks Apple menu Sleep while lid-protected Awake session active.
- No Developer ID; ad-hoc signed; no auto-update; no localisation.
