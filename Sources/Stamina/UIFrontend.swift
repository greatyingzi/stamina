import AppKit
import SwiftUI
import Foundation

/// Transient UI process. It owns no business state: it renders snapshots from the main
/// Stamina process and sends commands back. Exiting this process releases SwiftUI and
/// its GPU-backed window layers completely.
@MainActor
final class UIFrontend: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let mode: String
    private let value: String
    private let shell: AppShell
    private var window: NSWindow?
    private var panel: NSPanel?
    private var observers: [NSObjectProtocol] = []
    private var parentExitSource: DispatchSourceProcess?
    private var refreshTimer: Timer?
    private var lastSnapshotData: Data?

    static func run(mode: String, value: String) {
        let delegate = UIFrontend(mode: mode, value: value)
        let application = NSApplication.shared
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        application.run()
        _ = delegate
    }

    init(mode: String, value: String) {
        self.mode = mode
        self.value = value
        UIBridge.isMirror = true
        self.shell = AppShell(mirror: true)
        super.init()
        if let data = UIBridge.readSnapshotData() {
            lastSnapshotData = data
            if let snapshot = try? JSONDecoder().decode(UISnapshot.self, from: data) { shell.applyMirror(snapshot) }
        }
        if mode == "settings", let section = SettingsSection(rawValue: value) {
            shell.selectedSettingsSection = section
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // UI helpers must never outlive the business process that owns their state.
        let source = DispatchSource.makeProcessSource(identifier: getppid(), eventMask: .exit, queue: .main)
        source.setEventHandler { NSApp.terminate(nil) }
        source.resume()
        self.parentExitSource = source

        if mode == "intro" {
            showIntroPanel()
            return
        }

        observers.append(DistributedNotificationCenter.default().addObserver(
            forName: UIBridge.stateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            ExternalDisplayLog.write("UI state notification received (mode=\(self?.mode ?? "?"))")
            Task { @MainActor in self?.reloadSnapshot() }
        })

        // Distributed notifications are not reliable enough for state sync across the
        // transient UI process boundary (observed: snapshot changed, helper received
        // nothing). Poll the small snapshot file instead so the mirror always catches up.
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.reloadSnapshot() }
        }
        timer.tolerance = 0.05
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
        ExternalDisplayLog.write("UI helper ready mode=\(mode); snapshot poll started")

        if mode == "popover" { showPopoverPanel() } else { showSettingsWindow() }
    }

    private func reloadSnapshot() {
        guard let data = UIBridge.readSnapshotData(), data != lastSnapshotData else { return }
        if let snapshot = try? JSONDecoder().decode(UISnapshot.self, from: data) {
            lastSnapshotData = data
            shell.applyMirror(snapshot)
            ExternalDisplayLog.write("UI mirror applied modeManual=\(snapshot.fans.modeManual) target=\(snapshot.fans.targetRPM)")
        } else {
            ExternalDisplayLog.write("UI mirror snapshot decode failed")
        }
    }

    private func showPopoverPanel() {
        let size = NSSize(width: StaminaLayout.popoverWidth, height: StaminaLayout.popoverHeight)
        let frame = popoverFrame(size: size)
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = ""
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .ignoresCycle]
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false

        let hosting = NSHostingView(rootView: StaminaEntrance(anchor: .topTrailing, drop: -6) {
            PopoverRootView(
                shell: shell,
                onOpenSettings: { [weak self] in self?.openSettingsFromPopover() },
                onInstallHelper: { UIBridge.send("helper.install") },
                onQuit: { UIBridge.send("quit"); NSApp.terminate(nil) }
            )
        })
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.wantsLayer = true
        hosting.layer?.cornerRadius = StaminaLayout.popoverRadius
        hosting.layer?.masksToBounds = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hosting
        self.panel = panel

        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)

        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.endPopoverIfInactive() }
        })
    }

    private func shownAnchor() -> CGRect {
        let parts = value.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 4, parts[2] > 0, parts[3] > 0 else { return .zero }
        return CGRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3])
    }

    private func popoverFrame(size: NSSize) -> NSRect {
        let anchor = shownAnchor()
        let fallbackScreen = NSScreen.main ?? NSScreen.screens.first
        let screen: NSScreen
        if anchor != .zero {
            screen = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: anchor.midX, y: anchor.midY)) }) ?? fallbackScreen ?? NSScreen.screens[0]
        } else {
            screen = fallbackScreen ?? NSScreen.screens[0]
        }
        let visible = screen.visibleFrame
        var x: CGFloat
        var y: CGFloat
        if anchor != .zero {
            x = anchor.midX - size.width / 2
            y = anchor.minY - size.height - 6
        } else {
            x = visible.maxX - size.width - 12
            y = visible.maxY - size.height - 12
        }
        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        y = min(max(y, visible.minY + 8), visible.maxY - size.height - 8)
        return NSRect(x: x, y: y, width: size.width, height: size.height)
    }

    private func openSettingsFromPopover() {
        UIBridge.send("ui.open-settings", ["module": shell.selectedModule.rawValue])
        NSApp.terminate(nil)
    }

    private func endPopoverIfInactive() {
        guard mode == "popover", !NSApp.isActive else { return }
        NSApp.terminate(nil)
    }

    private func showSettingsWindow() {
        let hosting = NSHostingView(rootView: StaminaEntrance(anchor: .top, drop: -4) {
            SettingsView(shell: shell)
        })
        let newWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: StaminaLayout.settingsWidth, height: StaminaLayout.settingsHeight),
            styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false
        )
        newWindow.title = "Stamina Settings"
        newWindow.isReleasedWhenClosed = false
        newWindow.delegate = self
        newWindow.contentView = hosting
        newWindow.center()
        newWindow.setFrameAutosaveName("StaminaSettingsWindow")
        window = newWindow
        NSApp.activate(ignoringOtherApps: true)
        newWindow.makeKeyAndOrderFront(nil)
    }

    private func showIntroPanel() {
        let size = NSSize(width: StaminaLayout.introWidth, height: StaminaLayout.introHeight)
        let panel = NSPanel(
            contentRect: introFrame(size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = ""
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .ignoresCycle]
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = true

        let hosting = NSHostingView(rootView: LaunchIntroView(onFinish: { NSApp.terminate(nil) }))
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.wantsLayer = true
        hosting.layer?.cornerRadius = StaminaLayout.popoverRadius
        hosting.layer?.masksToBounds = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hosting
        self.panel = panel
        panel.orderFrontRegardless()
    }

    private func introFrame(size: NSSize) -> NSRect {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else {
            return NSRect(origin: .zero, size: size)
        }
        let visible = screen.visibleFrame
        return NSRect(
            x: visible.maxX - size.width - 12,
            y: visible.maxY - size.height - 12,
            width: size.width,
            height: size.height
        )
    }

    func windowWillClose(_ notification: Notification) {
        guard mode == "settings" else { return }
        refreshTimer?.invalidate()
        refreshTimer = nil
        window = nil
        NSApp.terminate(nil)
    }
}
