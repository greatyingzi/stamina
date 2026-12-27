import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    private var window: NSWindow?
    private let shell: AppShell

    init(shell: AppShell) {
        self.shell = shell
    }

    func show(section: SettingsSection = .general) {
        shell.selectedSettingsSection = section
        shell.refreshAll()

        if window == nil {
            let hosting = NSHostingView(rootView: SettingsView(shell: shell))
            let newWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 720, height: 560),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            newWindow.title = "Stamina Settings"
            newWindow.isReleasedWhenClosed = false
            newWindow.contentView = hosting
            newWindow.center()
            newWindow.setFrameAutosaveName("StaminaSettingsWindow")
            window = newWindow
        }

        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
