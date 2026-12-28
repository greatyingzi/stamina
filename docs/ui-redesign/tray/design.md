# Stamina R5 — Tray (menu-bar organizer) — design v0.1

**Status:** design proposal, 2026-12-28. No Tray code is in the app yet.
**Decision:** add Tray as the fourth big module; raise the minimum macOS version from 13 to **14.0 Sonoma** (same floor as Ice, whose APIs this module needs). Target release: **v0.3.0** after v0.2.4.
**Artifacts:** [research.md](research.md) · [reference-board.md](reference-board.md) · [shelf-mockup.png](shelf-mockup.png) · [settings-mockup.png](settings-mockup.png) · [directions.png](directions.png) · [shelf-mockup.html](shelf-mockup.html) · [settings-mockup.html](settings-mockup.html) · [directions.html](directions.html)

---

## 1. One-line concept

**Tuck the menu bar extras you don't use. One click on the chevron brings them all back.**

The module does one job: keep the menu bar for what you use, without deleting or disabling anyone's icons. The visible shelf is a tray; the real status items are temporarily brought back when clicked.

## 2. Users and jobs

- Regular user with a crowded notch-era MacBook: wants fewer icons in the menu bar, but still wants to reach WeChat/Calendar/Microphone without quitting them.
- Power user: wants a global shortcut to toggle the tray, and wants clicks to open the real menus, not a fake list.
- Privacy-sensitive user: currently gets zero permission prompts and no network; enabling Tray is opt-in and asks for **Accessibility + Screen Recording** with an explicit explanation. It is off by default.

## 3. Where the tucked icons go

We considered three placements (see [directions.png](directions.png)):

| Option | Placement | Verdict |
|---|---|---|
| **A — shelf under the right side of the menu bar** | A dark “tray” shelf appears directly below the menu bar, right-aligned under the status area, with captured icon tiles. A **dedicated chevron toggle** sits in the menu bar immediately beside Stamina's S icon. | **Chosen.** One click, stays near the menu bar's status zone, avoids the notch, does not cover the popover, and visually reads as an extension of the menu bar. |
| B — centered under the notch | Same shelf centered under the notch. | Rejected: only makes sense on notched Macs; sits far from the right-side status area and over the wallpaper center. |
| C — inside the Stamina popover | No floating shelf; a Tray tab in the popover with a big “Show all tucked icons” button. | Rejected as primary: requires opening the popover first (2 clicks); kept as fallback/empty/permission state. |

**Physical model:** the real status items are moved into a hidden section anchored by an invisible control status item (the Ice technique). The shelf displays captured snapshots. Clicking a tile temporarily brings the real item back into the menu bar, opens its real menu, then re-tucks it. Nothing is deleted, disabled or faked.

## 4. One-click “show all” — the hero interaction

### 4.1 The menu-bar chevron (primary)

- **Placement:** immediately right of Stamina's S icon; a separate small NSStatusItem, visually a pair with the S.
- **Visible only when Tray is enabled and at least one icon is tucked.** With zero tucked icons, no extra menu-bar clutter.
- **Hit target:** 34 × 26 pt button (visible glyph ~18 pt). Click anywhere on it; no hover required. Tooltip: “Show 5 tucked icons — ⌃⌥⌘T”.
- **Closed:** chevron down, ink/white template glyph. **Open:** chevron up and a subtle volt highlight (as in shelf-mockup.png), so users always know why the shelf is open.
- **Click:** toggles the shelf immediately. One click opens every tucked icon directly below the menu bar. No popover, no second click.
- **Right-click:** small menu — Show Tray / Tray Settings… / Restore all icons (when a restore is needed).
- **Count:** shown in the tooltip and in the shelf label; not as a number badge on the glyph, to keep the menu bar quiet.

### 4.2 Equivalent one-click paths

- **Global shortcut** (default ⌃⌥⌘T, configurable) toggles Tray. The same shortcut is shown in Settings → Tray and in the popover Tray tab.
- **Popover Tray tab**: a primary “Show all tucked icons” button (chevron glyph) — for users who already opened Stamina. The hero shows “5 icons tucked. One click opens them all.”
- **Settings → Tray**: the same primary button in the hero card.
- **Empty state:** “Nothing tucked yet” + “Manage icons” link; the chevron is hidden.

### 4.3 Shelf anatomy (chosen design)

- **Position:** top-left origin: x = screen right − 32, y = menu bar bottom + 8; on a notched Mac this is under the right status area, not under the notch. Anchored to the screen that owns the Stamina status item. Hide when the menu bar auto-hides (fullscreen).
- **Size:** height 72 px @2x in the mockup (≈36 pt at 1×), rounded 20 px (≈10 pt), width auto: label block + N × 39 px tiles + gaps. Max width = min(560 pt, screen width − 64); horizontal scroll past that; single row; no wrap.
- **Surface:** ink gradient (hero top → hero bottom), 1 px volt-ish border at 30%, soft shadow and faint volt glow. A small top pointer aligns under the chevron to attach the shelf to the toggle.
- **Tiles:** off-white rounded squares (39 px @2x in mockup, 36–40 pt in app), icon snapshot centered; off-white gives dark/colored icons contrast on the ink surface.
- **Label block:** mono “TRAY” + “5 tucked”, right border divider. The count is reassuring and explains why the chevron exists.
- **Hover:** tile lifts 1–2 px + brightens; tooltip shows item name + owning app. **Pressed:** scale 0.96. 120–180 ms ease-out.
- **Scroll:** only when more than fits; right edge fade; trackpad horizontal scroll; arrow keys move focus.

## 5. Interaction states and flows

### 5.1 Enable + permissions (first time)

Tray is **off by default**. Settings → Tray shows an enable card, not a wall of permission text:

1. “Enable Tray” → explains the two permissions and why (move/click menu bar items; capture icon snapshots). A **two-row permission card**: Accessibility, Screen Recording. Each row has status (Needed / Granted), “Grant” opens the right System Settings pane, and a short reason.
2. Wait/poll permission status; both granted → Tray enabled. If one is missing, Tray remains off and no item is moved.
3. **Nothing is auto-tucked on enable.** All items stay visible; user picks each item from the list, or uses a “Tuck all” option later. First-time default is safe.

Copy tone: “Tray only moves menu bar items and captures their icons. Nothing is sent anywhere.” Screen Recording is used only for menu-bar icon snapshots (in memory).

### 5.2 Opening the shelf

- Click chevron / hotkey / popover button → shelf opens: fade + scale from 0.96 to 1 over 160 ms ease-out; chevron flips up; volt highlight; shelf label updates count.
- If Tray has no tucked icons, the chevron is hidden and the hotkey opens the Tray tab in Settings.
- If macOS has hidden the menu bar (fullscreen), shelf stays hidden; opening Tray first moves screen/menu bar state appropriately; no forced menu bar appearance.

### 5.3 Clicking a tucked icon

1. User clicks a tile (left click) → shelf closes immediately (80 ms fade).
2. The real status item temporarily re-enters the menu bar at the nearest free slot (left of a visible target); its real menu opens near the menu bar.
3. When the menu closes, the item is returned to the hidden section; shelf shown again? **No** in v1: shelf returns only if it was pinned? Default is auto-hide ON: after opening an icon, the shelf stays closed. The chevron remains visible.
4. Right-click → same flow with the original context menu.
5. If there is no room: graceful notice **“Menu bar is full — hide another icon first.”**; no unrelated icon is force-hidden; shelf remains open.
6. Ice waits 25 ms after closing the bar before temp-show; our design copies that order.

### 5.4 Dismissal

- Click chevron again, Esc, click outside the shelf, or tap ⌃⌥⌘T.
- Auto-hide (default ON): after a tile opens its menu; after 8 s with no interaction; when the active screen changes.
- Auto-hide OFF: shelf remains until manually dismissed; useful while arranging icons.

### 5.5 State table

| State | Chevron | Popover Tray tab | Settings → Tray |
|---|---|---|---|
| Tray off / permissions missing | hidden | enable/permission card, 2 rows, Grant buttons | Enable + permission rows; list dimmed |
| Enabled, 0 tucked | hidden | empty state + Manage icons | all items visible; no hidden section |
| Enabled, ≥1 tucked | visible with count tooltip | count + Show all primary + auto-hide + Manage | hero Show all; list; behavior |
| Shelf open | chevron up + volt highlight | — | — |
| Clicking icon / menu open | unchanged | — | — |
| Tray disabled by user | hidden; all icons restored | — | Enable again |
| App crashes | hidden; restore on next launch | — | Restore all button |
| No room for temp-show | unchanged | — | notice |

### 5.6 Restore guarantees

- On quit/disable: restore every moved item to its original position before exit.
- Crash/force quit: restore on next launch; plus a “Restore all icons” row in Settings (enabled when needed); also verify the OS reflows items when our control status items disappear.
- Anchor section items should be invisible control NSStatusItems; original positions are stored in memory + UserDefaults for recovery.
- Tray never hides Stamina's own S/tray icons; skip items marked immovable/non-hideable (Clock, Siri, Control Center, FaceTime, Music Recognition, etc.).

## 6. Module UI

### 6.1 Popover: fourth module tab

Module rail becomes four equal tabs: **Awake · Charging · Fans · Tray** (keep the label “Charging” if it fits at 11 pt; fallback “Charge” only in the rail if not). Tray tab content is compact (336×456 stays fixed):

- Hero: ink card “5 icons tucked. / One click opens them all.” with tray glyph.
- Primary lime button: **Show all tucked icons** (chevron glyph); alternate path to the menu-bar chevron.
- Toggle row: Auto-hide after opening an icon (default ON).
- Link: “Manage icons” → Settings → Tray.
- If Tray is off: hero “A calmer menu bar.” + Enable Tray → permissions; empty state if zero tucked.

### 6.2 Settings: new Tray section

Sidebar order: General, Awake, Charging, Fans, **Tray**, About. Page header: kicker MODULE, title Tray, subtitle “A calmer menu bar, one click away.” See [settings-mockup.png](settings-mockup.png).

1. **Hero (ink card)** — “5 icons tucked away. Keep the bar for what matters.” + **Show all** primary button. This is the one-click path from the settings page.
2. **PERMISSIONS** — two-row card: Accessibility (“Granted · move & click menu bar items”), Screen Recording (“Granted · icon snapshots, in memory only”), each with status and Grant/Open Settings.
3. **TUCKED ICONS · 5** — a card list of captured icon + app name + item title + one switch per item. Switch ON = tucked; OFF = visible. Rows are 48 pt, hit target full row; no drag-and-drop in v1.
4. **BEHAVIOR** — Auto-hide after opening an icon; Toggle Tray shortcut; Restore all icons on quit; all in the same card.
5. Counts update live; if a menu bar item disappears, its row is removed after confirmation or simply greyed as missing.

### 6.3 Permission / empty / error states

- Permission denied: card + “Open System Settings” + exact two rows; module off; no hidden icons.
- Empty: no hidden items; chevron hidden; Settings list has a short explainer.
- No-room error: notice above shelf, with “Hide another icon” action → Settings Tray.
- Not hideable items: shown greyed in the list with a short reason (system item).

## 7. Accessibility / keyboard / copy

- Chevron has accessibility label “Show 5 tucked icons” / “Hide tray”; tooltip with shortcut.
- Tray shelf: focusable tiles, arrow-key move, Return/space opens, right-click; Esc closes; full hit areas ≥34 pt.
- Visible focus ring; contrast: off-white tiles on ink shelf; labels AA on ink; no color-only state (chevron direction + tooltip + highlighted border).
- Reduced motion: fade only, no scale; OS reduce motion respected.
- No hover-only info; hover brightens only.

## 8. System version + architecture impact

- Raise **minimum macOS from 13 to 14.0** in Package.swift, Info.plist (LSMinimumSystemVersion) and README requirements. This is the first module that uses ScreenCaptureKit / macOS 14-era APIs like Ice.
- No new root helper. Tray runs in the Stamina app; permissions are per-user Accessibility + Screen Recording.
- App UI additions: a second NSStatusItem (chevron) only when enabled with ≥1 tucked item; an NSPanel for the shelf; per-item config storage; event monitors while the shelf is open.
- **Resource budget:** Tray off = no extra status item, no polling, no screen capture (zero). Enabled idle target ≤ +2–3 MB own footprint over the 10.6 MB baseline; shelf open captures icons only on open, releases images on close; no background screenshots; no network. Probe must measure actual idle RSS/footprint.
- Module defaults: tray.enabled = false, autoHide = true, shortcut = ⌃⌥⌘T, no icons tucked. Store tucked item keys by bundle id + namespace + title (Ice-style stable identification) and refresh the list on open / menu bar change.
- New app version **0.3.0** for the new module.

## 9. Probe plan (before production UI)

**Goal:** prove the core on this machine (macOS 26.7.5, M1 Pro 14 in with notch) before building the module.

1. Permission onboarding: request Accessibility + Screen Recording; verify graceful denial and the exact System Settings panes.
2. Enumerate on-screen and hidden menu bar items: owner, title, frame, movable/hideable flags; test a few third-party status items.
3. Insert hidden control item; move 3 items into hidden section; show captures; click each from a shelf panel; confirm the real menus open; confirm they return.
4. Quit, normal termination, and kill -9: verify restore (and OS reflow); measure restore time.
5. Notch/external display/fullscreen tests; menu bar full / no-room case.
6. Measure idle footprint with Tray off, on with 0 and with 3 items; measure while shelf open.
7. Only if all pass → implement module; otherwise fall back to Thermals (no new permissions, shared SMC helper).

**Probe acceptance:** hide 3 items, click each and open the original menu, restore all on quit, restore after kill -9, no notch overlap, idle footprint delta within budget, permissions explainable in one card.

## 10. Risks and open questions

- **Permission friction:** Screen Recording + Accessibility are heavy asks; module off by default; if users refuse, Tray stays unavailable; other modules unaffected.
- **Private API fragility:** relies on WindowServer/SkyLight behavior and synthetic mouse drag; needs a real test on macOS 26 and a regression matrix for macOS 14/15/26. Ice itself targets 14+ for this reason.
- **Menus not ours:** clicking opens the original item’s real menu; if that app is misbehaving, not our menu. Some items can't be hidden; skip.
- **No room:** a full menu bar can prevent temp-show; notice, not force-hide other icons.
- **GPL-3.0 Ice:** clean-room implementation; no Ice code copied; no Ice assets in repo.
- **MacBook notch / display changes:** shelf right-aligned below menu bar; hide in fullscreen; follow the active screen.
- **Open question:** Should “Always hidden” become a second tier (not shown when Tray opens)? Not in v1; one tucked tier is clearer and matches one-click “show all”. Add later behind the same shelf if asked.
- **Open question:** Does the shelf stay open while the user reads an app's menu? No; the shelf closes first and the icon briefly reappears (Ice behavior); if a user dislikes the flicker, test a hold/overlay variant in the probe.

## 11. UI quality gates for mockups (concept stage)

- Reference: Ice/bar placement + Bartender mental model + Volt & Ink tokens; no copied images.
- Two hero mockups: one-click shelf + Settings Tray page; 90px thumbnail: chevron/shelf still visible.
- One primary action per screen (chevron / Show all); one main focus; no extra module features.
- Scores are concept-stage; final 10-item gate and 50/50 after implementation. Known gaps: icons in mockups are stand-ins; notch implemented as a black pill; actual menu bar materials differ on macOS 26; screen capture/permission visuals are simulated.
