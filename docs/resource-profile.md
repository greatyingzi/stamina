# Stamina resource profile — what "idle" really means

Measured on 2026-12-27 on the M1 Pro MacBook (macOS 26.7.5), with v0.2.2 binaries and the UI closed.

## Process model

Stamina is **two processes**, not one plain service:

| Process | Role | Own physical footprint | RSS (Activity Monitor style) |
|---|---|---:|---:|
| Stamina (menu-bar app) | NSApplication + NSStatusItem, keeps module state/timers, opens the UI on demand | **10.8 MB** | 38.8 MB |
| StaminaHelper (root LaunchDaemon) | passive XPC service: pmset lid lease, SMC charge/fan writes | **3.5 MB** | 12.1 MB |

- **Physical footprint** is what the process itself owns (private dirty pages and resident code it brought in). **RSS** includes shared system frameworks mapped into the process; that's why a bare AppKit status item already reports ~35.7 MB RSS.
- Measured baselines:
  - Minimal **AppKit status item** app (no SwiftUI, no Stamina logic, 20 lines): **9.39 MB** physical footprint, 35.7 MB RSS.
  - Minimal **Foundation RunLoop** Swift binary: **1.39 MB** physical footprint, 5.7 MB RSS.
  - Our full menu-bar app (SwiftUI views, three modules, timers): **10.8 MB** physical footprint — only ~1.4 MB above the bare AppKit floor.
  - Helper: **3.5 MB** physical footprint (already under 5 MB).

## Is 5 MB a reasonable target?

- For a **pure background service**: yes. The helper is already at **3.5 MB** physical footprint; a C/Objective-C rewrite could take it lower, but it is already in that class.
- For the **menu-bar app**: no, not while it is an AppKit NSStatusItem process. The measured AppKit-only floor is **9.4 MB** physical footprint, even with zero features and no SwiftUI. 10.8 MB is close to that floor; tuning SwiftUI/objects cannot halve it.
- If 5 MB is a hard requirement for the menu-bar process, the architecture must change:
  1. **Pure daemon + on-demand UI** — a tiny daemon (~1-2 MB) with no resident AppKit process; the UI is launched when needed. But then there is no always-visible menu bar icon.
  2. **Tiny AppKit/ObjC shell + UI in a separate process** — idle shell remains AppKit (~9 MB floor), so still not under 5.
  3. **C helper** — helper 3.5 MB → maybe 2-3 MB; modest gain, XPC rewrite cost.
- Conclusion: **5 MB for the helper is already true; 5 MB for the AppKit menu-bar app is below the framework floor.** 10.8 MB is not app waste — it is almost entirely AppKit + a small SwiftUI layer.

## What runs when no UI is open (v0.2.3)

- **Awake** (if a session is active): timer every 15s for the indefinite session; a timed session uses a 1s timer only for the countdown and to fire expiry. Lid lease reassertion happens on the 15s tick; the UI is not needed for this.
- **Charging**: battery + helper-state check every **30s** (was 15s). Battery percentage moves slowly; user actions/popover refresh trigger an immediate evaluation.
- **Fans**: the 3s poll runs **only while the Fans popover or Fans Settings page is open**; there is one read at launch; with no UI there is no fan timer. Helper returns Auto on its own; no background statistics are collected.
- **Helper**: no timer; passive XPC only. It only writes pmset/SMC when the app calls it (or restores pending journals at startup).
- **Popover / Settings**: SwiftUI trees are created lazily on first open and released on close (v0.2.2).
- So the background app is a controller + status item, not a realtime dashboard. The remaining periodic work is exactly what keeps the selected charge limit and awake/lid state correct.

## Possible next levels

- Disk: already 545 KB zip / 1.1 MB app (v0.2.2). Practical floor with current architecture; further gains only from quantized/omitted 1024 icon (~100-200 KB) or a C helper (~100 KB).
- Memory: bare AppKit floor 9.4 MB; our app 10.8 MB. Meaningful further cuts require dropping SwiftUI (load its UI in a separate process) or dropping the resident AppKit status item; both are architecture changes, not tuning.
- The most useful cheap trims were done in v0.2.3: remove the idle fan timer and slow the charge poll to 30s.

## How measured

~~~sh
vmmap -summary <pid>     # "Physical footprint"
ps -o pid,%cpu,rss,... -p <pid>
~~~
The helper footprint was read with sudo vmmap (root-owned process). A bare AppKit status-item probe and a Foundation RunLoop probe were compiled in /tmp with swiftc -O to measure the framework floors.

## v0.2.3 idle trim measurement

Measured idle after 25 s: app RSS 39.5 MB, own physical footprint 10.6 MB; helper RSS 12.0 MB; idle CPU 0.0%. Fan timer runs only while Fans UI is open; charging poll is 30 s. This is the same order as v0.2.2 (memory is dominated by AppKit/SwiftUI), while background wakeups are lower.
