# Stamina v0.2.16 — direct fan seek, animated mode pills, spinning fan

Follow-up to v0.2.15. Helper wire v4 unchanged.

## Changes

- **No Set RPM button.** The Manual target slider now applies live:
  - the mirror updates the thumb locally on every drag event (no 0.2 s snapshot lag while seeking);
  - main coalesces fast seek events to at most one `setFanMode(manual, …)` write per 0.12 s, always with the newest target; an in-flight write is followed by the latest pending value;
  - moving the slider while in Auto enters Manual at that target; the **Manual** button applies the current target, **Auto** hands control back to the system immediately;
  - mode intent is queued safely during an in-flight apply (Auto clicked while Manual is writing, or vice versa).
  - fixed a follow-up bug where an older helper callback overwrote a newer slider target (final target now equals the last seek value).
- **Selected-state motion for Auto/Manual and duration chips.** The previous `ButtonStyle` colour change did not animate visibly. The selected pill is now a single shared object via `matchedGeometryEffect` in `FanModeRow` and `DurationChipRow`, sliding between choices with the `tab` curve (220 ms easeInOut), with the label colours crossing over at the same time.
- **Live rotating fan glyph.** The fan inside the telemetry dial is now `StaminaFanBlades`: it spins at a speed derived from the real current RPM (about 0.5 rev/s at 1,200 rpm → 3 rev/s at 7,200 rpm; 0 rpm stops and settles upright). It runs at 60 Hz while the fans UI is visible, resets via the snapshot, and is static under Reduce Motion.
- **UI copy**: Set RPM removed; the target card now ends with the range and “applies live”.

## Verification

- Build + `--selftest`: ALL SELF-TESTS PASSED.
- Previews re-rendered: Fans popover/settings show no Set RPM button, a live-applied slider and the “applies live” caption; the selected Auto pill still renders correctly with the new matched-geometry background.
- Company Mac (M2 Air, macOS 15.6.1) on 0.2.16:
  - 20 seek events at 16 ms intervals (3000 → 3950 rpm): helper log shows only 3 writes — 3000, 3500, 3950 rpm — and the final snapshot/actual SMC target is **3950**, mode Manual/forced. Last value wins; no write storm.
  - UI after seek: “3,950 rpm” target, “Manual” telemetry label, no “Set RPM” button.
  - Auto button → helper `setFanMode(auto, 0)` → snapshot `modeManual=false`, macfan `Mode: auto`; Manual button → `setFanMode(manual, 3950)` → forced; restored to Auto.
- **Uncovered**: the fan’s live rotation was verified from code + preview initial frame, not from screen-recorded video (remote Screenshot TCC denied). Reduce Motion path verified by code, not a live system toggle.

## Docs refresh

- The public README promo stills, poster, contact sheet, `docs/app-preview-v3/*` SwiftUI renders and the 16 s promo video were regenerated from the 0.2.16 UI (Helper v4, no Set RPM, `applies live`). The previous public assets still showed the v0.2.3-era UI.

## Zip

- `Stamina-0.2.16.zip` (676000 bytes)
- SHA-256: `f9d636f01aeac7c0320f31e9933f8709a4c00907801f7057b5f72d9a93a049b2`
