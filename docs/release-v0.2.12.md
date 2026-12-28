# Stamina v0.2.12 — helper-missing popover layout fix

Patch release after v0.2.11. No feature changes.

## Fix

- When the helper was missing or needed an update, the Charging and Fans panels added their own StaminaNotice (with an Install helper button) at the bottom of the module. Combined with the footer, the Charging tab overran the fixed 456 pt popover and squeezed/clipped the footer; the Fans tab had different spare space, so the issue looked tab-dependent.
- The helper install action now lives in the **fixed footer**:
  - short status text: "Helper not installed" / "Helper update needed"
  - a compact "Install helper" button on every tab when the helper is missing/outdated
  - Quit stays to its right
- Per-tab helper "not ready" notices are hidden when the footer owns the install action. Other helper/charge errors still show in the panel.
- No popover height change, no new tabs/config, no extra features.

## Verification

- Selftests pass; release is Stamina 0.2.12, helper v4 unchanged.
- Debug previews now render helper v4 normal state and a simulated helper-missing state:
  - normal previews: "Helper v4 · running"
  - missing-helper Charging/Fans previews: single footer row, Install helper + Quit, no clipping, no per-tab notice.
- Release zip 626 KB, installed app 1.3 MB.
- Asset SHA-256: `cd92b579c2787f2a0460bb663d88f9067cdcca66b73f8030935846c29ffe316e`

## Upgrade

Helper wire v4 is unchanged from v0.2.11; no helper reinstall is needed if already on v4. Otherwise use Settings → General → Install helper… once.

~~~sh
brew update
brew upgrade --cask stamina
~~~

## Links

- Repo: https://github.com/greatyingzi/stamina
- Previous release: v0.2.11
- Charge limit research: docs/research-charge-control.md
