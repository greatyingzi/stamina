# Battery charge-control logic — competitor research

Date: 2026-12-28. Scope: desktop Mac charge-limit tools and the macOS-native limit.
All findings are from the vendors' own pages and, where available, source code;
source URLs are cited inline. This is a design note for the Stamina Charging module.

## Snapshot

| Product | Charge limit | Auto-discharge above the limit | Lower threshold / range | Calibration / 100% | Heat | Notes |
|---|---|---|---|---|---|---|
| **AlDente** | Free: stops charging above a chosen %. | **Automatic Discharge (Pro)** — when limit < current, discharge on AC to the limit; pause during calibration. Manual Discharge is free. | **Sailing Mode (Pro)**: lets the battery drift down from the upper bound to a lower bound, then charges back. Example in docs: 75–80%. Without sailing, docs say it normally charges/discharges slightly to hold the set point. | **Calibration Mode (Pro)** does 100% → 10% → 100%; recommended about monthly. | **Heat Protection (Pro)** pauses charging when the battery is too hot. | Intel + Apple silicon supported. |
| **BatFi** | 50–100%; macOS Tahoe 26.4+ native limit is 80–100% (BatFi adds below 80). | **Opt-in**: `allowDischargingFullBattery` defaults **false**. Can run on battery while plugged in (manual/automation). | **Sailing** is off by default (`sailingEnabled=false`). When enabled, first resolve is **10 below the limit** (80→70), clamped. | One-click **Charge to 100%**; reminds to run the battery down/full-charge; steps aside when macOS calibrates to 100. | Pause when hot; default switch on; warning constant 40 °C. | Rules by time/place, Low Power Mode triggers, app throttling, battery health. Source snapshot `85a3327` (MIT). |
| **Battery.app** (open source) | `battery maintain N`. | **Always** discharges to N on start (`battery discharge N`), then maintains. | No hysteresis array: at ≥N disable charging; **below N** enable charging. Loop sleeps 60 s. | No calibration/top-up; manual `battery discharge`. | None. | Uses CH0I=1 for discharge, CH0B/CH0C=02 for inhibit; shell loop; source snapshot `8288167`. |
| **macOS native** | Since Tahoe 26.4: 80–100% only (per BatFi). | Not exposed as a user feature in BatFi's comparison; native limit stops charging, BatFi handles extra discharge/full-charge cases. | Not user-selectable range. | macOS may periodically charge to 100 for calibration; BatFi yields and lets it return to the limit afterwards. | No hot-pause; no time/place rules. | BatFi comparison table: no rules by time/place, no pause when hot, no LPM-at-level. |

## Sources

- AlDente overview (free charge limiter, Discharge, Heat Protection, Calibration Mode, Sailing Mode, supported models): https://apphousekitchen.com/aldente-overview/
- AlDente feature details — Automatic Discharge (whenever limit < current, plug-in discharge; paused during calibration; example 92→80; raise limit to current+ to stop), Calibration Mode, Sailing Mode range 75–80: https://apphousekitchen.com/aldente-overview/features/
- BatFi site — native macOS Tahoe 26.4 limit 80–100; BatFi 50–100; hot pause over 40 °C; one-click Charge to 100; time/place rules; macOS periodic calibration: https://micropixels.software/batfi/
- BatFi source — `sailingEnabled=false`, `sailingResumeLevel=nil`, `allowDischargingFullBattery=false`, sailing first resume 10 below: https://github.com/rurza/BatFi (snapshot 85a3327). See `BatFiKit/Sources/DefaultsKeys/DefaultsKeys.swift`, `BatFiKit/Sources/AppShared/SailingRange.swift`, `BatFiKit/Tests/AppSharedTests/SailingRangeTests.swift`.
- Battery.app README + `battery.sh` — "Discharges your battery until it reaches 80%, even when plugged in"; `battery discharge` uses CH0I=1; maintenance loop toggles CH0B/CH0C at the target: https://github.com/actuallymentor/battery (snapshot 8288167), `battery.sh`.

## Important differences in semantics

### 1. "80–85" can mean two different things

- **Hysteresis (sailing)**: charge to the upper bound, then let the battery drift down while on AC, stay in the range, charge again at the lower bound. Lower bound = resume point.
- **Set point hold**: charge to a single point and hold it there (AlDente's normal limiter; BatFi default; Battery.app's maintain loop).

Stamina's `stop=85` / `resume=80` is the **hysteresis** model (the UI has always named them Stop at / Resume below). AlDente's Sailing docs explicitly say the battery "normally charges and discharges slightly to stay at the set percentage" and Sailing gives a range instead — so a few percent of drift at the upper bound is normal for this class of tool.

### 2. Auto-discharge is an explicit optional feature for most competitors

- AlDente exposes **Automatic Discharge** as a Pro toggle; manual Discharge is a separate button.
- BatFi's full-battery auto-discharge switch defaults **off**.
- Battery.app always pre-discharges to the target.

Stamina 0.2.11 currently **always** auto-discharges above 85. That matches the user's 80–85 closed-loop expectation, but is more aggressive than the default of AlDente or BatFi. A visible "discharge above limit" switch (default on, with the current behavior) would make the behavior explicit and give an escape hatch.

### 3. Calibration and temporary full charge are common

- AlDente: Calibration Mode 100 → 10 → 100, monthly; Sailing/Auto Discharge paused during calibration.
- BatFi: one-click **Charge to 100%**, reminders, and yields to macOS calibration.
- Battery.app: manual discharge.
- Stamina 0.2.11 has no full-charge override/calibration. A running 80–85 band benefits from an occasional "Charge to 100%" (one-shot, then return to the band) and/or a calibration reminder. This is a low-cost, useful next feature; it is not required for the band itself.

### 4. Heat and multiple controllers

- AlDente Pro and BatFi both pause charging when the battery gets hot (BatFi uses a 40 °C warning constant and enables hot pause by default).
- BatFi explicitly tells users to turn off macOS's own limit and Optimized Battery Charging; AlDente likewise is a separate controller. Stamina currently only warns about AlDente.
- Native macOS Tahoe 26.4+ limit is 80–100% only and has no time/place/heat controls per BatFi's comparison.

## Observed on the company Mac (Stamina 0.2.11, M2 Air)

- 0.2.11 uses CH0I to force discharge; verified CH0I=1 → `pmset` "Battery Power / discharging" while AC is attached, CH0I=0 → AC/charged.
- The first run discharged from 100% to the stop 85%, then entered holding; battery reading continued down 85→80 with AC attached and `allowed=false`.
- At 80% Stamina set `allowed=true` and the helper accepted `setChargingAllowed(allow)`, but `pmset` still said "80%; AC attached; not charging" for over 10 minutes. Turning Stamina's limit **off** at that point did not start charging either. This is confirmed in the system log: `PowerUIAgent ... Limited charging to 80 for reason 'optimizedBatteryCharging'` (20:06–20:23 on 2026-12-28). It is macOS Optimized Battery Charging, not the Stamina state machine.
- Therefore: before drawing conclusions from the 80→85 leg, check for and disable macOS Optimized Battery Charging / native charge limit (and other charge controllers). This is exactly the conflict BatFi documents.

## Recommendations for Stamina

1. **Keep the current 85/80 hysteresis + CH0I discharge**; it matches AlDente Sailing + Automatic Discharge and Battery.app's discharge-first behavior. Do not remove auto-discharge just because older tools default it off — the user explicitly wants a true 80–85 band.
2. **Add an explicit setting** "Discharge above the limit" (default on) and show it in the Charging page. That is the smallest competitor-aligned choice between AlDente/BatFi style and the user's expected behavior.
3. **Add "Charge to 100%" as a one-shot override** (resume the normal band after unplug or after one full charge). BatFi and AlDente both have a way to leave the band for a trip/calibration.
4. **Add a calibration reminder** (monthly full cycle or one-shot prompt) rather than auto-running 100→10→100.
5. **Warn when another controller is active**: macOS native charge limit (26.4+), Optimized Battery Charging, AlDente, BatFi. The current README only names AlDente.
6. Optional later: pause charging above ~40 °C (SMC battery temperature); time/place rules and Low Power Mode triggers are BatFi's scope, not Stamina's core.
7. Keep the 5-point range configurable through the existing Stop at / Resume below fields; BatFi's first sailing range default is 10 points, AlDente's example is 5, Battery.app has none. 5 is a valid tight setting, not a bug.

## Bottom line

Stamina's current logic is in line with the **more advanced** competitor behaviors: AlDente Pro's Automatic Discharge + Sailing Mode and Battery.app's discharge-first maintain. The two gaps that would most improve it are (a) making auto-discharge an explicit toggle and (b) a temporary Charge-to-100/calibration path, plus a clear warning about other charge controllers.

## Chosen scope after review

User decision (2026-12-28): **keep it simple, keep only the core**. Competitor extras stay research, not roadmap:

- Keep: Charging on/off, **Stop at 85 / Resume below 80**, and the one-way **auto-discharge above 85% on AC** (CH0I) that makes the band real. Status: charging / holding / discharging. Discharging/holding stops at the upper bound; below 80 resumes. Disable/quit/crash restores normal charging.
- Do **not** add now: auto-discharge toggle, Charge-to-100 top-up, calibration mode/reminder, heat protection, time/place rules, battery temperature, extra controller detection, per-rule automation.
- No new app code for these extras; competitor research remains reference only.
