import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let shell: AppShell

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

        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        // NSHostingView + the whole settings tree are dropped when the window closes.
        window = nil
    }
}
