# Stamina R5 — Tray (menu-bar organizer) — design v0.1

**Status:** design proposal, 2026-12-28. **Revision 3** (same day): the company-Mac screenshot shows real status items are variable-width native captures, not square icons. 46 pt slot pitch, native captures, no white tiles, shelf surface matches the menu bar. See §13 — it supersedes the tile/slot numbers in §12.2 and §4.3. **Revision 2** added the three tiers and drag-and-drop settings (see §12; supersedes §4.3 and §6.2). No Tray code is in the app yet.
**Decision:** add Tray as the fourth big module; raise the minimum macOS version from 13 to **14.0 Sonoma** (same floor as Ice, whose APIs this module needs). Target release: **v0.3.0** after v0.2.4.
**Artifacts:** [research.md](research.md) · [reference-board.md](reference-board.md) · [shelf-mockup.png](shelf-mockup.png) · [shelf-layouts.png](shelf-layouts.png) · [shelf-appearance.png](shelf-appearance.png) · [settings-tiers-mockup.png](settings-tiers-mockup.png) · [settings-mockup.png](settings-mockup.png) · [directions.png](directions.png) · [shelf-mockup.html](shelf-mockup.html) · [shelf-layouts.html](shelf-layouts.html) · [settings-tiers-mockup.html](settings-tiers-mockup.html) · [settings-mockup.html](settings-mockup.html) · [directions.html](directions.html)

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
# Revision 2 — three tiers + adaptive grid (supersedes §4.3 and §6.2)

## 12.1 Three tiers (matches Ice’s section model, with a More button)

The previous revision had only visible/tucked. We now use **three tiers**:

| Tier | UI label | Where it appears | How to see it |
|---|---|---|---|
| 1 | **VISIBLE** / In menu bar | Real status item stays in the menu bar | Always |
| 2 | **TRAY** / Tucked | In the shelf at the right under the menu bar | One click on the menu-bar ▾ chevron (or ⌃⌥⌘T) |
| 3 | **MORE** | Not in the default shelf | Click the fixed footer **MORE ▾ N** inside the shelf; it appends tier 3 below the same grid; label becomes **LESS ▴** |

- Ice calls these Visible / Hidden / Always Hidden. Ice reveals Always Hidden through a second (smaller) control chevron, Option-click and a hotkey; we adapt the same three-section model to the requested **More button inside the shelf**.
- The menu-bar ▾ one-click still shows **all tier 2** icons (the previous “show all” promise). Tier 3 is intentionally one extra step inside the shelf.
- Tier 3 footer is a **fixed 30 pt full-grid-width bar** at the bottom of the shelf, not a tile in the grid. It exists only when tier 3 has at least one item. Text: **MORE ▾ N** (N = tier 3 count) when collapsed; **LESS ▴** when expanded.
- Clicking MORE is a **single two-state toggle**: one click appends **ALL tier-3 items** below the tier-2 grid in one render (with a subtle divider) — not one row at a time, no paging, no second “show more”. No tier-3 item is withheld. Footer label becomes **LESS ▴**; clicking it collapses **all** tier 3 back to tier 2. Next shelf open starts collapsed again.
- Chevron visibility: **any item in tier 2 or tier 3**. If tier 2 is empty but tier 3 has items, the shelf opens with TRAY · 0 and the MORE footer is visible; clicking MORE shows them. One-click promise still covers tier 2.
- Popover Tray tab hero and count refer to tier 2 (N tucked); tier 3 count lives only in the More footer and Settings board.
- Clicking a tier-3 icon uses the same real-menu flow: shelf closes, original item temp-shows in the menu bar, real menu opens, item re-tucks to tier 3. Auto-hide remains default ON.

## 12.2 Adaptive shelf layout (many + irregular icons)

The shelf is **not a single infinite horizontal strip**. It is one grid that grows from a slim bar to a 4-row card:

- **Slot grid:** 8 slot units per row maximum. 44 pt pitch = 36 pt tile + 8 pt gap. Row height 44 pt. Padding 16 pt. Header 24 pt. Fixed footer 30 pt when tier 3 exists.
- **8 slots per row is the hard max.** With icon-only tiles: up to 8 per row. With wide text items: 1–2–3 slots each, so fewer per row. This is what “a row max” means: **8 slot units, not 8 arbitrary items**.
- **Width:** panel width = the widest row in slot units × 44 − 8 + 32 pt padding, capped at 8 slots (376 pt). One row with 4 icons can be a narrow 6-unit (or 5-unit) bar; 4 rows at 8 units is the full 376 pt card. Rows never center: the grid is left-aligned, every tile sits in its slot column, the last row is left-aligned. Header and footer align to the grid's left edge.
- **Height:** 1 row = slim bar (~112 pt including header/padding); 2, 3, 4 rows = progressively taller card. **Max 4 rows visible.** More than 32 slot units (or tier 2 + expanded tier 3 over 32 units) = **vertical scroll inside the same 4-row card**; footer stays pinned; no fifth row grows. On clicking MORE, auto-scroll to the first tier-3 item.
- **Header:** top-left TRAY · N tucked in mono; count = tier 2 count (or TRAY · 0). Divider optional.
- **Irregular items (with text):**
  - measure the captured menu-bar item's natural width;
  - round up to whole slots, minimum 1, **maximum 3 slots** (≤ 124 pt);
  - 1 slot = 36×36 tile; 2–3 slots = an off-white pill within the same row height (36 pt); captured image scaled to fit, never stretched; long text > 3 slots is scaled down and its full name lives in the tooltip / Settings row;
  - still on the same fixed grid, vertically centered in the 44 pt row; no separate alignment line.
  - Example: a Battery 85% text item is a 2-slot wide pill; 4 icon tiles + 1 wide text = 6 units, not 5 items in 5 columns.
- **Packing order:** sequential; fill row left→right; if the next item does not fit in remaining units, start the next row. Do not reorder to bin-pack. Order is the user's order from Settings board (default: original menu bar order).
- **Scrolling:** vertical inside grid only; horizontal scroll only if a single item somehow exceeds 3 slots (it does not). At 4 rows and no overflow, no scroll indicator. Faded top/bottom edge when scrolled. Trackpad scroll and keyboard arrow navigation.
- **Notch / screen:** right-aligned, top = menu bar bottom + 8 pt, right = screen right − 32 pt; clamp to screen; avoid notch. Shelf width ≤ 376 pt, so it never reaches the notch on a 14 in MacBook.
- **Tier 3 expanded:** one click reveals **all** tier-3 items in the same grid after tier 2; width = widest row across both; footer label becomes LESS ▴. If tier 2 + all tier 3 exceed 4 rows / 32 slot units, the full tier-3 set is still present in the grid and scrolls inside the 4-row card — never only a subset. The More button is separate from the grid and never counted as an icon tile.
- Mock: [shelf-layouts.png](shelf-layouts.png) shows 1, 2, 3, 4 rows; 6, 16, 24, 32 slot units; icon-only and wide text examples.

## 12.3 Settings → Tray: three-column drag board (replaces the flat list)

Mock: [settings-tiers-mockup.png](settings-tiers-mockup.png), editable [settings-tiers-mockup.html](settings-tiers-mockup.html).

- Layout group: **VISIBLE | TRAY | MORE** three columns side by side; same order as the shelf; three columns fit the 720×560 Settings content width (≈300 pt each at 2× mock).
- Column headers: label + count; one-line description: “Always in the menu bar.” / “Shown by default when the shelf opens.” / “Only after the Tray's More ▾ button.”
- Each item is a draggable chip: captured icon tile + app/name + drag handle. Non-hideable / system items appear greyed and are not draggable (Clock, Siri, Control Center, FaceTime, Music Recognition; Ice's rule).
- **Drag between columns = change tier.** Dragging Visible → Tray hides the real item; Tray → Visible restores it; any → MORE moves it behind the expand button. Dropping onto a column highlights that column with a volt border and shows “DROP HERE”. Dragging inside a column reorders; reading order = tray order. Apply immediately after drop; if move fails, chip snaps back and a notice names the item.
- **Keyboard/accessibility fallback:** each chip has a context menu Move to → Visible / Tray / More and a “Reorder…” action; drag is not the only path. Focus ring on chips and drop targets.
- Add/remove: a menu bar item that isn't currently running appears as “missing” greyed with label, not available. New items appear in VISIBLE by default and can be dragged. No automatic sorting after the user has dragged; first launch uses menu-bar order.
- Tier 3 exists only if there is at least one chip in MORE; board always shows the MORE column (empty drop target if none).
- Ice reference: its Menu Bar Layout settings shows one LayoutBar per section (Visible/Hidden/Always Hidden) and text “Drag to arrange your menu bar items”; its drag/drop is the logic model. Ice also supports Command-drag directly in the menu bar — we can add that as a later convenience, not v1. Ice's always-hidden section is toggled by a second control chevron / Option-click / hotkey; our More button in the shelf is the requested variant.

## 12.4 Updated flow summary

- Default after enabling: all items VISIBLE; no auto-tuck.
- User drags icons to TRAY or MORE in Settings; board counts update; shelf content updates.
- Menu-bar ▾ / ⌃⌥⌘T / Show all = tier 2 grid, 1 click.
- If tier 3 exists, shelf footer **MORE ▾ N**; one click = append **all** tier 3 at once, label LESS ▴, auto-scroll to the first; click again = collapse all; no incremental reveal, no paging.
- Click any tile (either tier) → shelf closes → real item temp-shows → real menu → re-tuck → auto-hide.
- Max 8 slot units/row, max 4 visible rows, overflow scrolls; wide text items count 1–3 slots; grid left-aligned.
- Restore/quit/crash behavior, permissions, auto-hide, shortcuts and memory budget from earlier sections stand.

## 12.5 New mockup links

- [shelf-layouts.png](shelf-layouts.png) — 1–4 row adaptive grid, unit math, wide text item, More footer.
- [settings-tiers-mockup.png](settings-tiers-mockup.png) — three-column drag-and-drop Settings Tray page.
- [settings-tiers-mockup.html](settings-tiers-mockup.html) — editable source.
- [shelf-layouts.html](shelf-layouts.html) — editable source.

# Revision 3 — real status-bar items are variable-width native captures (supersedes §12.2 tile/slot numbers and §4.3 surface)

## 13.1 Evidence — company Mac, 2026-12-28

User supplied a manual screenshot of the company Mac menu bar (M2, macOS 15.6.1; not copied into the repo). Window-server enumeration on that Mac lists 12 third-party menu-bar windows, all 24 pt tall, widths from 32 to 108 pt:

| Item | Width (pt) | What it actually is |
|---|---:|---|
| Stamina | 51 | S mark + ∞ text |
| ChatGPT | 38 | swirl icon |
| SparkWatch | 108 | yellow dot + green play triangle + “19/s” + “≈136W” (colored text, wide) |
| DSH Go Mac | 38 | waveform bars + “21s” |
| FlClash | 82 | icon + two-line “0 B/s / 985 B/s” stat |
| RustDesk | 34 | circular arrows |
| UU远程 | 35 | folded-paper icon |
| LM Studio | 38 | rounded window icon |
| Tailscale | 38 | dot-grid icon |
| Lark Helper | 49 | bird icon + badge “3” |
| uTools | 32 | compact icon |
| TextInputMenuAgent | 44 | keyboard + text (输入法) |

Control Center/system items follow at 42/38/32/34/159 pt (non-hideable set).

Conclusion: the earlier uniform 36×36 white tile grid is wrong for this product. It would stretch, recolor or lose: the two-line FlClash stats, the yellow/green SparkWatch text, the Lark badge, the DSH waveform+text, and the S+∞ combination.

## 13.2 New layout: native captures on a fixed slot grid

- **Each tile is a native capture** of the real menu-bar item: keep its natural width, height, colors, multi-line text, badge and waveform. No white card, no background tile, no recolor, no stretch.
- **Slot grid:** 46 pt pitch, 8 slot units per row maximum, row height 44 pt. Each item takes the smallest whole span that holds its native width: 1 slot ≤ 40 pt, 2 slots ≤ 86 pt, 3 slots ≤ 132 pt; maximum 3 slots. The capture is centered in its span; the row starts at slot 0; last row left-aligned.
- **Real sample math:** 51→2, 38→1, 108→3, 38→1, 82→2, 34→1, 35→1, 38→1, 38→1, 49→2, 32→1, 44→2 = **18 units**. That is **3 rows (8 + 8 + 2)** at max 8 units per row — not a 1-row strip and not 12 equal columns.
- **Width:** panel width = widest row × 46 + 32 pt padding, capped at 8 units → 400 pt max. One row = slim bar; 2–4 rows = card; no per-row centering.
- **Height / overflow:** row 44 pt; header 24; footer 30 when tier 3 exists; **max 4 visible rows (32 units)**. More than 32 units scrolls vertically inside the card; footer pinned.
- **Shelf surface matches the menu-bar appearance:** dark menu bar → dark translucent shelf (white captures read correctly); light menu bar → light translucent shelf (dark captures read correctly). Optionally sample the average menu-bar tint like Ice’s IceBarColorManager. This is the default; no user-facing appearance editor in v1. The old fixed ink surface + white tiles is gone.
- **Header / footer:** TRAY · N tucked top-left in mono, contrast color picked for the shelf surface; full-grid-width MORE ▾ N footer (single toggle, all tier 3 at once; see §12.1). 
- **Hit areas:** capture width + 8 pt horizontal padding, row height 44 pt; minimum 34 pt; whole item is a click target; tooltip shows app name + full item text.
- **Tiers unchanged:** tier 2 fills first; MORE one click appends **all** tier 3 at once; no partial/paging; tier 3 uses the same grid.
- Mock: [shelf-layouts.png](shelf-layouts.png) now shows the real company Mac shapes/2-line stats/wide items and the 18-unit → 3-row sample.

## 13.3 What changed in the mockups

- shelf-layouts.png/html: rebuilt from faux square glyph tiles to native-width captures: S ∞, swirl, SparkWatch (yellow dot + green play + 19/s ≈136W), DSH (waveform + 21s), FlClash two-line 0 B/s / 985 B/s, RustDesk, UU远程, LM Studio, Tailscale, Lark + 3, uTools, TextInput. The 1/2/3/4-row cards show actual unit math (8, 16, 18, 32 units).
- settings-tiers-mockup stays a three-column drag board; chips use app names + small icons (Settings is a manager, not the shelf).
- shelf-mockup.png is the placement/one-click hero concept; its white tiles are superseded by this revision.
- The user screenshot itself is not copied into the repo.

## 13.4 Rules unchanged

- 8 slot units max per row; max 4 rows; overflow scroll; wide text items count by native width (1–3 slots); rows left-aligned; capture centered in span.
- MORE is a two-state toggle: one click reveals all tier 3; LESS collapses all.
- Tier semantics, drag-and-drop board, permissions, auto-hide, restore, min macOS 14, resource budget from earlier sections stand.

## 13.5 Shelf surface is auto — not fixed ink

Mock: [shelf-appearance.png](shelf-appearance.png), editable [shelf-appearance.html](shelf-appearance.html).

- **Dark menu bar → dark frosted shelf** with the white captures. **Light menu bar → light frosted shelf** with the dark captures. Same captures, same widths, same 46 pt slot grid; the surface follows the menu bar's contrast.
- The decision is driven by the **actual menu bar appearance** (its icons/backdrop luminance), not by NSAppearance alone: a light-mode Mac with a dark wallpaper can still have a dark (white-icon) menu bar.
- Optional refinement: sample the average menu bar tint like Ice's IceBarColorManager and tint the frosted glass accordingly; fall back to system appearance.
- No “Light/Dark/Ink” theme editor in v1. Because captures are native (no white tile behind them), forcing the opposite surface would make black icons invisible or require recoloring; the automatic match is the correct default.
- If a manual override is added later, it must recolor/normalize the captured bitmaps or reintroduce a tile; that is a separate design decision.

