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
  - XPC protocol StaminaHelperProtocol: version, ping, lid acquire/release, charge acquire/release, configureChargeBand, setChargingAllowed, readChargingInhibited, readFans, setFanMode; wire version = 3 (v2-generation protocol extended with configureChargeBand).
  - LidSleepPolicy (pmset disablesleep 1/0 + pending journal).
  - ChargePolicy: detects charge-control family by SMC key presence and never by macOS version: bfF0/bfD0/bfE0 firmware-managed (bfD0=upper, bfE0=lower: ui32 percentages little-endian; activation bfF0=0x02; required write order bfF0=00 → bfD0=upper → bfE0=lower → bfF0=02; allowed=true → bfF0=00, readback verified); CHTE Tahoe (4 bytes: 01 00 00 00 inhibits, 00 00 00 00 allows); CH0B/CH0C legacy (02 inhibits, 00 allows). The active band is configured by XPC configureChargeBand(stopPercent,resumePercent) and defaults to 85/80. On this Mac CH0B/CH0C/CHTE all return keyInfo result 132 (not found) while bfF0/bfD0/bfE0 exist, so the firmware-managed path is used. Every SMC call now checks the SMC result field (not only kern_return).
  - FanPolicy (FNum, F0Ac, F0Mn, F0Mx, F0Tg, F0Md; manual = FnMd=1 + FnTg floatLE; auto = FnMd=0; readback poll; pending journal).
  - SMCClient: Swift IOKit AppleSMC layer (ported from macfan-rs): 80-byte KeyData buffer, offsets key 0 / dataSize 28 / dataType 32 / command 42 / bytes 48; read/write/keyInfo; flt, fpe2, ui16, ui8 decode.
- **LegacyMigration**: copies Awake prefs from com.greatyingzi.decaf into com.greatyingzi.stamina once; bootouts/removes the old com.greatyingzi.decaf.login LaunchAgent.
- **LoginItemManager**: per-user LaunchAgent com.greatyingzi.stamina.login; SMAppService.mainApp remains .notFound for ad-hoc builds on this OS; legacy login agent cleanup by migration.
- **LidHelperInstaller**: osascript admin prompt → install-helper.sh; script bootouts/removes legacy com.greatyingzi.decaf.helper plist, old /Library/Application Support/Decaf, /Applications/Decaf.app; installs wire version 3 and clears stale SleepDisabled.

## XPC leases and fail-safe

- Lid leases: Set of connection UUIDs per helper process; first acquire enables pmset disablesleep 1; last release or invalidation disables.
- Charge lease: acquire/release per connection; only lease holder may setChargingAllowed. Last release or invalidation calls setAllowed(true). If charge is inhibited, helper writes charge-limit.pending before the SMC write; helper startup restores allowed=true and removes it.
- Fan ownership: setFanMode(manual) adds the connection UUID to fanOwners; ignore if failed; last owner releases/invalidate sets Auto; helper startup with fan-manual.pending sets Auto.
- App crash/quit: XPC invalidation triggers helper side releases; assertions release with process; modules reset on addInvalidationHandler and retry.
- Helper restart: launchd KeepAlive restarts; pending journals restore harmless defaults before serving; app retries through 15s/3s timers and popover refresh.
- Helper v1 / first wire-2 helper: version XPC missing or version < 3 → ChargeModule/FanModule set needsHelper; Awake still works via ping/lid. Popover footer shows "Helper needs update"; settings HelperStatusRow offers Install helper. configureChargeBand uses a non-invalidating proxy so an older helper lacking it does not churn the shared lid lease.
- Single instance: main.swift checks NSRunningApplication(withBundleIdentifier: com.greatyingzi.stamina) excluding self; exit(0) if another instance exists.

## Charging decision logic (testable)

ChargeModule.nextAllowed:
- if currently allowed → percent < stop
- if currently inhibited → percent <= resume
Defaults: stop 85, resume 80; stop range 50–95 step 5; resume range 40–(stop−5).
Evaluate only when enabled + helper wire version 3 + charge lease; on battery: allowed=true and status inactiveBattery; new AC connection: allowed=true first (charge to stop). 15s timer; parameters changing triggers evaluate immediately. All SMC writes done in helper; setChargingAllowed(false) writes pending journal; setAllowed(true) clears it.

## Fan decision logic (core)

- All fans get the same target RPM, clamped per fan to [min, max].
- FnMd=1 then FnTg float32 LE bytes; helper polls readback up to 1.5s; failure rolls back to Auto and clears journal.
- Manual ownership tracked per connection; Auto writes FnMd=0 to all; helper polls all forced=false.
- App reads fans via readFans JSON (index,current,min,max,target,forced); refresh every 3s; target RPM range from all fans; setting stored as fans.targetRPM (default 3000).

## Known verification status (updated on this machine)

- Build: swift build passes; selftest passes (Awake assertions/defaults, charge hysteresis, lid journal).
- Preview: docs/app-preview-v2 (ImageRenderer; native Form/Slider replaced by custom StaminaSlider/StaminaSwitch for renderability).
- Live: v0.1.1 helper installed at 14:18; Stamina app 0.2.0 installed at 16:35; old Decaf app removed and old login agent removed; first helper v2 approved/installed 16:44; AlDente quit & login item removed.
- SMC discovery (17:00-17:25): CH0B, CH0C and CHTE all return keyInfo result 132 (not found); enumerating 2181 keys finds **bfF0 (ui8) / bfD0 (ui32) / bfE0 (ui32)** and CHIE. ChargePolicy was rewritten to auto-detect firmware-managed bfF0/bfD0/bfE0 first, then CHTE, then CH0B/CH0C, and to pass the 85/80 band via configureChargeBand. `--smc-keys` / `--smc-probe` now print SMC result fields. Firmware charge-limit activation still awaits the second helper update.
- Fan attempt with the first helper v2: F0Tg target 3000 was accepted and current rose to ~2998/2994 rpm, but F0Md readback stayed 0, so the old strict check rolled it back. FanPolicy now accepts a manual target if FnTg readback matches (mode readback differences on some Apple Silicon firmware are tolerated); app keeps command mode state. Verify after helper update.
- First wire-2 app update at 17:31 caused repeated invalidation because calling configureChargeBand on a helper lacking it invalidates the shared NSXPC connection (framework-level). Wire helper version was therefore bumped to 3. At 17:54 the wire-3 app bundle was installed and relaunched; it treats wire 2 as too old: Awake/lid works, Charging/Fans show Helper update needed and do not call configure, so no churn (verified helper log stable). The old helper process (PID 88434, wire 2) still runs until the update is approved.
- The administrator prompt (osascript pid 1924, child of the old app which was killed at 17:50) is still waiting; SecurityAgent is running but hidden because the screen is locked since 16:49 (CGSSessionScreenIsLocked=Yes). A macOS notification + WeChat reminder were sent.
- Side investigation: a temporary same-bundle-id probe app could connect/ping the old helper (1000 concurrent connections, +2.3 MB RSS, no crash); normal-user kill/kickstart of the root helper failed; user-mode bf writes return not-privileged (255); AlDente helper was started but its XPC rejects our unsigned client (4097), so it could not be used as an alternate writer.</br>
- After unlock + helper wire 3 update, resume and verify: bfF0=02 + bfD0=85 + bfE0=80 readback, then allow (bfF0=00), fan manual 3000 + auto, fail-safe on quit/crash.

## Known limits

- Physical lid-close test; helper restart live test (root); low-battery stop and timed expiry live tests.
- AlDente conflict: AlDente was running during earlier v0.1.1; quit/removed its login item for 0.2 migration. Its CH0B key is absent on this Tahoe firmware, so its limit was ineffective. Only one charge controller should run.
- Firmware-managed bfF0 mode: above the upper limit, Apple firmware may stop drawing wall power and use the battery, so percentage can drop (same as batt describes).
- SleepDisabled=1 blocks Apple menu Sleep while lid-protected Awake session active.
- No Developer ID; ad-hoc signed; no auto-update; no localisation.
