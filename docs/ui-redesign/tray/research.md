# Tray module — open-source feasibility research

Date: 2026-12-28. Machine: MacBookPro18,3 (M1 Pro, 14 in with notch), macOS 26.7.5.
Primary reference: Ice (jordanbaird/Ice), inspected at commit 11edd39 (shallow clone of main, 2026-12-28). Ice is GPL-3.0; Stamina is MIT — Ice is a behavioral reference only, no code is copied.

## Why Ice is the reference

Ice is a mature open-source menu bar manager. Its README lists the features we care about:

- hide menu bar items
- an always-hidden section
- show hidden items in a separate bar (the Ice Bar) — this is the “收纳条” pattern
- auto rehide
- show hidden items by hover / click / scroll
- drag-and-drop layout, menu bar item spacing, appearance customization

Source: https://github.com/jordanbaird/Ice — README “Features/Roadmap”.
Ice states its minimum is macOS 14, because it uses system APIs available starting with macOS 14.

## How Ice implements it (source findings)

All paths below are under Ice/ in the repository at commit 11edd39.

### 1. Menu bar item discovery

- MenuBarItem is backed by a WindowInfo (a WindowServer window with an owner PID, title and frame).
- MenuBarItemInfo classifies the window by owning app bundle id / title.
- Window frames and the window list use Bridging helpers; WindowInfo also uses CGWindow-level APIs.
- Items with no movable/hideable flag are skipped. MenuBarItemInfo.swift defines immovableItems = clock, siri, controlCenter and nonHideableItems = audioVideoModule, faceTime, musicRecognition. The MVP must do the same: skip, don’t force.

### 2. Sections are anchored by invisible status items

MenuBarItemInfo.swift defines:

- iceIcon — a visible control item
- hiddenControlItem — the separator after the visible section
- alwaysHiddenControlItem — the second separator

Ice moves other apps’ items relative to these control items (MenuBarItemManager.swift, MoveDestination leftOfItem/rightOfItem; move(item,to:) around line 1075). Hidden items are simply placed past the visible boundary (offscreen); they are not removed from their apps. This is the key trick: no injection into other apps, no private status item API needed beyond the WindowServer geometry + event moves.

### 3. Ice Bar — the shelf

IceBar.swift is a separate NSPanel, not part of the main Ice popover.

- Placement: below the menu bar. updateOrigin(for:) calculates y as screen.frame.maxY − menuBarHeight − barHeight; x is either clamped to the menu bar control item center, to the mouse pointer, or to the right screen edge.
- Content: captured images of the hidden menu bar items (ScreenCaptureKit; icon cache), horizontal scroll when needed.
- Click: IceBarItemView closes the panel, waits 25 ms, then calls itemManager.tempShowItem(item, clickWhenFinished: true, ...). It closes itself first so the temporary reveal doesn’t fight the panel.
- Dismissal is controlled by the main navigation state; auto-rehide/show-on-hover behavior is in MenuBar navigation.

### 4. Clicking a tucked icon: temp-shown, click, re-tuck

MenuBarItemManager.swift, tempShowItem around line 1300:

1. If the item is already on screen, just click it.
2. Otherwise, find the application menu frame and a visible target item with enough room.
3. Move the hidden item left of that visible target with a synthetic drag (slowMove/move).
4. Click it with a CGEvent (left or right button).
5. Watch for the newly opened menu window; wait for the menu to close; return the item to the hidden destination.
6. If there is not enough room in the menu bar, Ice shows an NSAlert (“Not enough room to show …”).

So the user sees the icon briefly reappear in the menu bar and its real menu drop down; the shelf is only a launcher. The menu is not reconstructed or faked.

### 5. Permissions

PermissionsManager.swift, lines ~20–45 lists exactly two permissions:

- Accessibility (AccessibilityPermission)
- Screen Recording (ScreenRecordingPermission)

IceBar.swift (line ~311) explicitly says: “The Ice Bar requires screen recording permissions.” Moving items needs CGEvent posting (Accessibility); capturing item images and menu bar appearance needs ScreenCaptureKit (Screen Recording).

No root helper is involved in this module.

### 6. Risks visible in the source

- Screen Recording + Accessibility are heavy permission asks; users can deny.
- The method depends on WindowServer window geometry and on the CGEvent drag/click model; OS updates can change it. Ice pins itself to macOS 14+ for this reason.
- Some items are immovable or non-hideable; system Clock/ControlCenter are in that set.
- Temporary reveal needs a free menu bar slot; if the menu bar is full, Ice shows an alert.
- GPL-3.0: independent implementation only; do not copy code, assets or screenshots into the MIT Stamina repo.

## Other references

- Bartender — https://www.macbartender.com/ — closed source. Good UX reference for “hide items, reveal on demand”, but no implementation evidence.
- Apple Human Interface Guidelines — https://developer.apple.com/design/human-interface-guidelines/menu-bar — system conventions for menu bar extras and status items.
- Ice README screenshots: Ice Bar is shown as a bar directly below the menu bar, horizontally near the Ice menu bar icon.

## Conclusions for Stamina

1. It is feasible, but only through the same combination of public + private APIs Ice uses. There is no clean public-only route to enumerate and move other apps’ status items.
2. A core “Tray + shelf + click original icon” MVP is a smaller version of IceBar + a subset of MenuBarItemManager: sections, one shelf, temp-show/click/return, permissions, restore.
3. The minimum system version should be raised from macOS 13 to macOS 14.0 (same as Ice). This matches the user’s decision and removes conditional code for older systems.
4. Build a small probe first: enumerate, hide 3 items, click one from the shelf, restore, measure idle memory, and test crash/quit behaviour on this Mac (macOS 26.7.5, notch screen).
5. Permission and GPL constraints are design requirements, not afterthoughts: the module is off by default, asks for both permissions with an explicit explanation, never auto-hides items without the user choosing them, and uses clean-room code.
## Addendum — Ice's three sections + layout settings (for our three-tier model)

Found after the first revision, relevant to the three-tier requirement.

### Three sections

MenuBarManager.initializeSections creates exactly three sections: visible, hidden, alwaysHidden. Each owns a control status item:

- visible -> the visible Ice icon
- hidden -> hiddenControlItem (large chevron)
- alwaysHidden -> alwaysHiddenControlItem (small chevron)

MenuBarSection.show() has a different path for each:

- visible while useIceBar: iceBarPanel.show(section: .hidden) (the shelf displays the hidden section)
- hidden: the hidden section's control / the panel shows hidden items
- alwaysHidden: iceBarPanel.show(section: .alwaysHidden) when Ice Bar is in use
- without Ice Bar: normal section show/hide uses control item states to reveal (visible/hidden/alwaysHidden) with showItems/hideItems.

Always-hidden is separately controllable: Advanced Settings has "Enable always-hidden section" and "Always-hidden section can be shown"; ControlItem.performAction triggers the always-hidden section on Option-click (when that setting is on); there is also a toggleAlwaysHiddenSection hotkey action. The hidden control and always-hidden control are two chevrons (large/small) in the menu bar divider. This differs from the user's requested "expand button inside the shelf"; our design keeps Ice's three-section model but replaces the separate control with the shelf's MORE footer button.

### Layout settings / drag

- MenuBarLayoutSettingsPane.swift: header "Drag to arrange your menu bar items", a tip that Command+drag in the menu bar also works, and one LayoutBar per enabled section, stacked vertically. Each section has its own title (Visible Section / Hidden Section / Always Hidden Section).
- MenuBarLayoutSettingsPane requires Screen Recording permission; without it, "Menu bar layout requires screen recording permissions".
- LayoutBar shows captured item images in a horizontal bar; draggable models let the user reorder items and drag them between sections. This is the logic we adapt to a three-column board (VISIBLE / TRAY / MORE) inside our 720×560 Settings window.
- Ice's maximum row/height is not prescribed the same way: its layout bars are horizontal strips for settings, and the Ice Bar itself is a horizontal strip with scrolling. Our adaptive 8-slot × max-4-rows grid is a Stamina-specific decision for the shelf.

### Implication

- Adopt the three-section naming and drag-between-sections logic; keep our own visual language.
- Ice's always-hidden is revealed by a separate control (Option-click/hotkey), not by a button inside the Ice Bar. The user's requested MORE button in the shelf is a small, clearer adaptation: same three sections, one shelf, one footer button.
- Clean-room implementation continues: we take the interaction model, not code.

## Addendum — company Mac real-world sample (Revision 3)

The company Mac (Apple M2, macOS 15.6.1) menu bar was captured by the user on 2026-12-28 and the status-item windows were enumerated via WindowServer. Twelve third-party items were measured, all 24 pt high, widths 32–108 pt:

Stamina 51 (S + ∞), ChatGPT 38, SparkWatch 108 (yellow dot + green play + 19/s ≈136W), DSH Go Mac 38 (waveform + 21s), FlClash 82 (two-line 0 B/s / 985 B/s), RustDesk 34, UU远程 35, LM Studio 38, Tailscale 38, Lark Helper 49 (bird + badge 3), uTools 32, TextInputMenuAgent 44 (keyboard + 输入法).

With a 46 pt slot pitch this is 2+1+3+1+2+1+1+1+1+2+1+2 = 18 slot units → 3 rows at max 8 per row.

### Implication

- Uniform 36×36 icon tiles are wrong: they lose the two-line stats, colored text, badges, waveforms and the S + ∞ combination. Use native captures (natural width, colors, multi-line text), no tile background, no recolor, no stretch.
- Slot pitch 46 pt, item spans 1–3 slots (≤40 / ≤86 / ≤132 pt), max 8 units/row, max 4 rows, overflow scroll.
- Shelf surface must match the menu bar appearance (dark bar → dark shelf, light bar → light shelf), otherwise captured white/black icons lose contrast. Ice has IceBarColorManager to sample average menu-bar color — same idea, simpler first version can follow system appearance / menu bar tint.
- This is Stamina-specific; Ice's Ice Bar shows captured images on a tinted bar and does not impose a square grid.

