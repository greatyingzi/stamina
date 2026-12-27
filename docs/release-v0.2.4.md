# Stamina v0.2.4 — About links + README social links

A small release that makes the author links visible in the app and on the repository page. No module logic changed.

## What changed

- **Settings → About** now has three link buttons under the MIT/open-source line:
  - **Repository** — https://github.com/greatyingzi/stamina
  - **X / Twitter** — https://x.com/greatYiTin
  - **Ko-fi** — https://ko-fi.com/yingzi62662
  - Buttons use the existing AboutCard / Volt & Ink tokens (recessed rounded pills, lime icon, ink label), with URL tooltips and NSWorkspace open.
  - Replaced the old single GitHub text link with this row; added “MIT License · Open source” and “No telemetry · No accounts”.
- **README**:
  - top badges for GitHub, X (@greatYiTin), Ko-fi
  - a **Links** section near the bottom with repository, X, donation
  - added the About screen to the raw SwiftUI renders list
  - version references bumped to 0.2.4; About preview shows Version 0.2.4 and the new link pills
- Version 0.2.4 in bundle.sh / version fallback; 551 KB zip (string changes after 0.2.3).

## Verification

- swift build debug passes; --selftest passes.
- Settings-about preview renders 720×560 content at 2×: Version 0.2.4, Repository / X / Twitter / Ko-fi pills visible, no clipping.
- Release bundle codesign verifies; installed Stamina 0.2.4 runs with helper wire 3; SleepDisabled=1; charge is holding (bfF0=02, bfD0=85, bfE0=80); fan helper responds.
- Zip 551 KB · installed app 1.1 MB · main 624 KB · helper 154 KB · icon 288 KB.
- Asset SHA-256: 6b322eca2a3ae2e9dbf5dfe6a9125b878b24e215825dd3aa714e1c299af59d1b

## Promo assets

The v0.2.3 promo video/poster remain attached to this release as well:
- Stamina-promo.mp4 — 16 s UI-first promo (6.84 MB)
- poster.png

## Install

~~~sh
brew update
brew upgrade --cask stamina
# or brew install --cask greatyingzi/tap/stamina
~~~

Ad-hoc signed, not notarised; first launch quarantine workaround if needed:
~~~sh
xattr -dr com.apple.quarantine /Applications/Stamina.app
~~~

## Links

- Repo: https://github.com/greatyingzi/stamina
- X / Twitter: https://x.com/greatYiTin
- Ko-fi: https://ko-fi.com/yingzi62662
- Previous release: v0.2.3
