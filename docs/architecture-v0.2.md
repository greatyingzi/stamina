# Stamina v0.2 architecture

> Renamed from Decaf; see architecture-v0.1.md for the single-module history.
> 2026-12-27

## Components

- **Stamina.app** (Swift/SwiftUI + AppKit, LSUIElement): one status item, one popover, one 720×560 settings window.
  - **AppShell**: owns the shared HelperClient, AwakeModule, ChargeModule, FanModule, module/settings selection, helper version state, legacy migration.
  - **AwakeModule** (formerly AppModel): session, durations, display/lid/low-battery settings, IOPM assertions (PreventUserIdleSystemSleep, PreventUserIdleDisplaySleep when Caffeine mode, PreventSystemSleep fallback), lid lease.
  - **ChargeModule**: 85/80 hysteresis (nextAllowed), 30s refresh, helper v2 version gate, charge lease, AC/battery state, AlDente detection.
  - **FanModule**: fan read polling every 3s only while Fans UI is visible (one-shot at launch), Auto/manual target RPM, JSON fan decode, helper v2 gate.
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
- Helper restart: launchd KeepAlive restarts; pending journals restore harmless defaults before serving; app retries through the 15s Awake / 30s Charging timers and popover refresh; Fan polling is on-demand.
- Helper v1 / first wire-2 helper: version XPC missing or version < 3 → ChargeModule/FanModule set needsHelper; Awake still works via ping/lid. Popover footer shows "Helper needs update"; settings HelperStatusRow offers Install helper. configureChargeBand uses a non-invalidating proxy so an older helper lacking it does not churn the shared lid lease.
- Single instance: main.swift checks NSRunningApplication(withBundleIdentifier: com.greatyingzi.stamina) excluding self; exit(0) if another instance exists.

## Charging decision logic (testable)

ChargeModule.nextAllowed:
- if currently allowed → percent < stop
- if currently inhibited → percent <= resume
Defaults: stop 85, resume 80; stop range 50–95 step 5; resume range 40–(stop−5).
Evaluate only when enabled + helper wire version 3 + charge lease; on battery: allowed=true and status inactiveBattery; new AC connection: allowed=true first (charge to stop). 30s timer; parameters changing triggers evaluate immediately. All SMC writes done in helper; setChargingAllowed(false) writes pending journal; setAllowed(true) clears it.

## Fan decision logic (core)

- All fans get the same target RPM, clamped per fan to [min, max].
- FnMd=1 then FnTg float32 LE bytes; helper polls readback up to 1.5s; failure rolls back to Auto and clears journal.
- Manual ownership tracked per connection; Auto writes FnMd=0 to all; helper polls all forced=false.
- App reads fans via readFans JSON (index,current,min,max,target,forced); refresh every 3s only while the Fans popover/settings page is visible; target RPM range from all fans; setting stored as fans.targetRPM (default 3000).

## Known verification status (live on this Mac, 2026-12-27)

- Build and --selftest pass (Awake assertions/defaults, lid journal, charge hysteresis, charge/fan defaults with PreviewHelperClient).
- SMC keys (2181 enumerated): CH0B, CH0C, CHTE all return keyInfo result 132 (not found); bfF0 (ui8), bfD0/bfE0 (ui32) present. Firmware-managed mode. Every SMC read/write checks the SMC result field; normal-user writes to bf keys return result 255 (not privileged); helper is root.
- Charging live: AC 100% -> bfF0=02, bfD0=85 (55 00 00 00), bfE0=80 (50 00 00 00), readInhibited=true, charge-limit.pending. Limit off -> bfF0=00, readInhibited=false, pending removed; on -> bfF0=02. Band change while holding 80/75 -> bfD0=80 (50 00 00 00), bfE0=75 (4b 00 00 00); restore 85/80. Fix: configureChargeBand reapplies an active firmware limit when the band changes.
- Fans live: manual 3000 -> helper setFanMode ok; both target=3000, forced=true, current ramps to ~3000, fan-manual.pending; auto -> target=0, forced=false, current 0, pending removed. Fixes: fan index comparison (was F0 vs 0, so manual verification always failed); target readback poll extended to 4s (firmware target update lags); verified with F0Md/F0Tg and macfan status.
- Lid live: SleepDisabled=1 with lid-awake.pending while session active. UURemote was observed clearing SleepDisabled 0 while our lease was still held; HelperService.addLidLease now always calls LidSleepPolicy.enable() (pmset -a disablesleep 1) even when the UUID lease is already in the set. Verified SleepDisabled=1 after refresh and again after 18s timer reassert.
- Fail-safe live: kill -9 app -> helper invalidated lid/charge/fan -> SleepDisabled=0, bfF0=00, readInhibited=false, fans target=0/forced=false, all journals removed. Relaunch -> auto-start -> lid acquire, configureChargeBand, setChargingAllowed(inhibit) ok, bfF0=02, fans auto.
- Helper restart live: kickstart -k twice. Startup restored pending lid/charge/fan, bfF0=00, fans auto, SleepDisabled=0. First restart: app reacquired via stamina://refresh. Second restart: no refresh; at next 15s timers helper logged lid acquire + configureBand + inhibit; SleepDisabled=1, bfF0=02, fans auto. Root cause of prior non-reconnect: XPC in-flight gates were not cleared and NSXPCConnection can survive/reconnect while helper leases are empty. Fixes: clear in-flight flags on invalidation; reassert lid lease every 15s, charge lease/band/desired state every 30s; always re-enable pmset in helper lid acquire.
- Migration: new stamina login agent / old decaf login agent removed; new helper wire 3 installed via helper installer; legacy daemon gone. AlDente quit + login removed; AlDente helper (started for side test) killed; stale admin prompt/SecurityAgent killed.
- Artifact: Stamina-0.2.0.zip 1.4 MB, SHA-256 53a5985766bfb628ff0cb7e52c092b9191facc383948e44586a3737115213b15; installed app 2.6 MB; helper 216 KB; app RSS ~46 MB, helper cold ~11 MB, idle CPU 0.0%.

## Known limits

- Physical lid-close test (physically closing the lid) not done; low-battery stop and timed expiry live tests not done (code/self-tests only).
- AlDente conflict: AlDente was quit/removed from login; its CH0B key is absent on this Tahoe firmware, so its limit was ineffective. Only one charge controller should run.
- Firmware-managed bfF0 mode: above the upper limit, Apple firmware may stop drawing wall power and use the battery, so percentage can drop (same as batt describes).
- SleepDisabled=1 blocks Apple menu Sleep while lid-protected Awake session active.
- No Developer ID; ad-hoc signed; no auto-update; no localisation.
