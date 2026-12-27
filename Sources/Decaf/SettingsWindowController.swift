import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    private var window: NSWindow?
    private let model: AppModel

    init(model: AppModel) {
        self.model = model
    }

    func show(tab: SettingsTab = .general) {
        model.selectedSettingsTab = tab
        model.refreshSystemState()

        if window == nil {
            let hosting = NSHostingView(rootView: SettingsView(model: model))
            let newWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 580, height: 580),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            newWindow.title = "Decaf Settings"
            newWindow.isReleasedWhenClosed = false
            newWindow.contentView = hosting
            newWindow.center()
            newWindow.setFrameAutosaveName("DecafSettingsWindow")
            window = newWindow
        }

        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
