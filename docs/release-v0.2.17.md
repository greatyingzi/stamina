# Stamina v0.2.17 — missing CH0I is no longer a battery error

Patch after v0.2.16. Helper wire v4 unchanged; no helper reinstall needed.

## Fix

- On firmware-managed Macs (bfF0/bfD0/bfE0) that lack the CH0I forced-discharge key, `ChargeModule` treated the helper's "CH0I not available" reply as a persistent error: the charging panel showed "Charging paused. CH0I not available" and retried the unsupported write.
- The first "CH0I not available" reply now marks discharge as unsupported for the session: the retry stops, `helperMessage` is cleared, status stays `holding`, and the battery detail uses plain copy: *"Charging paused at 90%. This Mac can't discharge above 85% — resumes below 80%."*
- Other CH0I failures (write failed / readback mismatch) still surface as real errors. The capability cache resets on helper invalidation and when the charge limit is toggled, so a restarted helper is re-probed.
- Added two self-test checks: "CH0I not available" is classified as a capability limit; "CH0I write failed" is not.

## Verification

- `swift build` + `--selftest`: ALL SELF-TESTS PASSED (including the two new CH0I classification checks).
- Local Mac (firmware-managed bfF0/bfD0/bfE0 path, CH0I key absent) on 0.2.17: charging panel status is holding, `helperMessage` cleared, and the 90% battery detail reads *"Charging paused at 90%. This Mac can't discharge above 85% — resumes below 80%."* — no CH0I wording in the UI; the helper logs the unsupported reply once per session.
- Company Mac updated to 0.2.17 (CH0I-capable path unchanged; discharge still works).

## Docs refresh

- Public README screenshots, `docs/app-preview-v3/*`, promo stills, `poster.png`, contact sheet and the 16 s promo were regenerated from the 0.2.17 UI (Version 0.2.17 / Helper v4).

## Zip

- `Stamina-0.2.17.zip` (676,564 bytes)
- SHA-256: `0a975fa71f2bd38f2a122a58a6f0491a9d55bc70a4d5adfbbcfaf76b586ed8a3`
