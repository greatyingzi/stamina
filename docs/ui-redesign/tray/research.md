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
