import AppKit
import SwiftUI
import Combine

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let shell: AppShell
    private var cancellables = Set<AnyCancellable>()

    init(shell: AppShell) {
        self.shell = shell
        super.init()
    }

    func show(section: SettingsSection = .general) {
        shell.selectedSettingsSection = section
        shell.refreshAll()

        if window == nil {
            let hosting = NSHostingView(rootView: SettingsView(shell: shell))
            let newWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: StaminaLayout.settingsWidth, height: StaminaLayout.settingsHeight),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            newWindow.title = "Stamina Settings"
            newWindow.isReleasedWhenClosed = false
            newWindow.delegate = self
            newWindow.contentView = hosting
            newWindow.center()
            newWindow.setFrameAutosaveName("StaminaSettingsWindow")
            window = newWindow
        }

        if cancellables.isEmpty {
            shell.$selectedSettingsSection
                .receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.updateFanPolling() }
                .store(in: &cancellables)
        }

        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        updateFanPolling()
    }

    private func updateFanPolling() {
        let active = window != nil && window?.isMiniaturized == false && shell.selectedSettingsSection == .fans
        shell.fans.setUIActive("settings", active)
    }

    /// Explicit close path for the command URL / diagnostics.
    func close() {
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        shell.fans.setUIActive("settings", false)
        cancellables.removeAll()
        let closing = (notification.object as? NSWindow) ?? window
        window = nil
        // Release the window's hosting hierarchy and its AppKit backing layers now, not at
        // the next app launch. SwiftUI/AttributeGraph keep some process-wide caches, so also
        // ask malloc to return free heap pages to the OS.
        closing?.delegate = nil
        closing?.contentView = nil
        closing?.orderOut(nil)
        _ = malloc_zone_pressure_relief(nil, 0)
        ExternalDisplayLog.write("UI event: settings window closed; window=\(closing != nil ? 1 : 0); pressure relief called")
    }
}
