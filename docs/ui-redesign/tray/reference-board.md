# Tray module — reference board

Task: add a menu-bar “Tray” module: tuck selected status icons, one-click show all, click to open the original menu, restore on exit. macOS 14+ minimum. Volt & Ink design system.

| # | Reference | Borrow | Do not borrow |
|---|---|---|---|
| 1 | Ice — https://github.com/jordanbaird/Ice | hidden-item section, separate shelf, temp-show then click the real menu, item classification, auto rehide | full appearance editor, spacing, profiles, drag layout (later), GPL code |
| 2 | Ice README — https://github.com/jordanbaird/Ice#readme | the Ice Bar screenshot: bar directly below the menu bar; separate bar for hidden items | huge feature list, menu bar tinting, hover/scroll gestures in MVP |
| 3 | Bartender — https://www.macbartender.com/ | commercial-quality “keep the menu bar for what you use” mental model; discoverable expand action | paywall patterns, appearance presets, triggers |
| 4 | Apple HIG — Menu Bar — https://developer.apple.com/design/human-interface-guidelines/menu-bar | system status item size, contrast and placement conventions | no public hide-other-items API; private bridging is unavoidable |
| 5 | Volt & Ink — ../design-spec.md | ink hero surfaces, off-white tiles, volt-lime accent, rounded pills, mono labels | coffee imagery, cream/caramel, generic Plex/Stats dashboard |
| 6 | Linear / Raycast — https://linear.app/ + https://www.raycast.com/ | one primary action per surface; compact captions; strong hover/pressed feedback | crowded feature grids, red command-palette glow |
| 7 | Things — https://culturedcode.com/things/ | calm light UI, readable type ladder, restrained shadows | over-generous whitespace in a floating shelf |

## Decisions

- **Placement:** a shelf directly below the menu bar, right-aligned under the status area (not centered under the notch, not inside the Stamina popover). The standalone shelf is the only way to deliver a true one-click “show all tucked icons”; the popover Tray tab is the fallback/secondary surface.
- **One-click control:** a dedicated chevron toggle in the menu bar, immediately right of Stamina’s S icon. Visible only when Tray is enabled and at least one icon is tucked. It opens the shelf with every tucked icon. A global shortcut and a primary button in the popover/settings are alternates.
- **Physical model:** hidden items live in an off-screen hidden section anchored by an invisible control status item; the shelf shows snapshots. Clicking an item temporarily returns the real item to the menu bar, opens its real menu, then re-tucks it.
- **Core only:** visible / tucked per item, one shelf, one-click toggle, shortcut, auto-hide, restore, two permissions. No appearance editor, spacing, profiles, drag-and-drop, search, triggers in v1.
- **Mockups:** shelf-mockup.png (menu bar + shelf + toggle), settings-mockup.png (Settings → Tray), directions.png (A/B/C placement).
