import AppKit
import SwiftUI
import Combine

@MainActor
final class StatusBarController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let statusItem: NSStatusItem
    private let popover: NSPopover
    private let openSettings: () -> Void
    private let openAbout: () -> Void
    private let quit: () -> Void
    private var cancellables = Set<AnyCancellable>()

    init(
        model: AppModel,
        openSettings: @escaping () -> Void,
        openAbout: @escaping () -> Void,
        quit: @escaping () -> Void
    ) {
        self.model = model
        self.openSettings = openSettings
        self.openAbout = openAbout
        self.quit = quit
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.popover = NSPopover()
        super.init()

        configureButton()
        configurePopover()
        observeModel()
        updateStatusItem(isActive: model.isActive, remainingSeconds: model.remainingSeconds, showCountdown: model.showCountdownInMenuBar)
    }

    private func configureButton() {
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(statusButtonClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.toolTip = "Decaf"
        button.imagePosition = .imageLeading
        button.setAccessibilityLabel("Decaf")
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = NSSize(width: 336, height: 444)
        popover.contentViewController = NSHostingController(
            rootView: MenuBarView(
                model: model,
                onOpenSettings: { [weak self] in self?.openSettingsFromPopover() },
                onQuit: { [weak self] in self?.quit() }
            )
        )
    }

    private func observeModel() {
        Publishers.CombineLatest3(model.$isActive, model.$remainingSeconds, model.$showCountdownInMenuBar)
            .receive(on: RunLoop.main)
            .sink { [weak self] isActive, remainingSeconds, showCountdown in
                self?.updateStatusItem(isActive: isActive, remainingSeconds: remainingSeconds, showCountdown: showCountdown)
            }
            .store(in: &cancellables)
    }

    private func updateStatusItem(isActive: Bool, remainingSeconds: Int?, showCountdown: Bool) {
        guard let button = statusItem.button else { return }

        let symbolName = isActive ? "cup.and.saucer.fill" : "cup.and.saucer"
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Decaf")
            ?? NSImage(systemSymbolName: "cup.and.saucer", accessibilityDescription: "Decaf")
        image?.isTemplate = true
        button.image = image

        if isActive && showCountdown {
            if let seconds = remainingSeconds {
                button.title = DurationOption.formatCountdown(seconds)
            } else {
                button.title = "∞"
            }
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
            button.imagePosition = .imageLeading
        } else {
            button.title = ""
            button.imagePosition = .imageOnly
        }

        button.toolTip = isActive ? "Decaf — keeping the Mac awake" : "Decaf — idle"
        button.setAccessibilityLabel(isActive ? "Decaf, keeping the Mac awake" : "Decaf, idle")
    }

    @objc private func statusButtonClicked(_ sender: Any?) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        model.refreshSystemState()
        guard let button = statusItem.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func openSettingsFromPopover() {
        popover.performClose(nil)
        openSettings()
    }

    private func showContextMenu() {
        let menu = NSMenu(title: "Decaf")

        let toggleItem = NSMenuItem(
            title: model.isActive ? "Stop Keeping Awake" : "Start Keeping Awake",
            action: #selector(menuToggleSession),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let durationSubmenu = NSMenu(title: "Keep Awake For")
        for option in DurationOption.presets {
            let item = NSMenuItem(title: option.displayName, action: #selector(menuStartDuration(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = option.id
            if model.isActive && model.activeDurationID == option.id {
                item.state = .on
            }
            durationSubmenu.addItem(item)
        }
        let durationItem = NSMenuItem(title: "Keep Awake For", action: nil, keyEquivalent: "")
        durationItem.submenu = durationSubmenu
        menu.addItem(durationItem)

        menu.addItem(.separator())

        let displayItem = NSMenuItem(
            title: "Let the Display Sleep",
            action: #selector(menuToggleDisplaySleep),
            keyEquivalent: ""
        )
        displayItem.target = self
        displayItem.state = model.allowDisplaySleep ? .on : .off
        menu.addItem(displayItem)

        let lidItem = NSMenuItem(
            title: "Keep Awake With Lid Closed",
            action: #selector(menuToggleLidAwake),
            keyEquivalent: ""
        )
        lidItem.target = self
        lidItem.state = model.keepAwakeWithLidClosed ? .on : .off
        menu.addItem(lidItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let aboutItem = NSMenuItem(title: "About Decaf", action: #selector(menuOpenAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Decaf", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuToggleSession() {
        model.toggle()
    }

    @objc private func menuStartDuration(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String {
            model.start(durationID: id)
        }
    }

    @objc private func menuToggleDisplaySleep() {
        model.setAllowDisplaySleep(!model.allowDisplaySleep)
    }

    @objc private func menuToggleLidAwake() {
        model.setKeepAwakeWithLidClosed(!model.keepAwakeWithLidClosed)
    }

    @objc private func menuOpenSettings() {
        openSettings()
    }

    @objc private func menuOpenAbout() {
        openAbout()
    }

    @objc private func menuQuit() {
        quit()
    }
}
