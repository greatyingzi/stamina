import AppKit
import SwiftUI
import Combine

@MainActor
final class StatusBarController: NSObject, NSPopoverDelegate {
    private let shell: AppShell
    private let awake: AwakeModule
    private let statusItem: NSStatusItem
    private let popover: NSPopover
    private let openSettings: (SettingsSection) -> Void
    private let openAbout: () -> Void
    private let quit: () -> Void
    private var cancellables = Set<AnyCancellable>()

    init(
        shell: AppShell,
        openSettings: @escaping (SettingsSection) -> Void,
        openAbout: @escaping () -> Void,
        quit: @escaping () -> Void
    ) {
        self.shell = shell
        self.awake = shell.awake
        self.openSettings = openSettings
        self.openAbout = openAbout
        self.quit = quit
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.popover = NSPopover()
        super.init()

        configureButton()
        configurePopover()
        observeModels()
        updateStatusItem(isActive: awake.isActive, remainingSeconds: awake.remainingSeconds, showCountdown: awake.showCountdownInMenuBar)
    }

    private func configureButton() {
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(statusButtonClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.toolTip = "Stamina"
        button.imagePosition = .imageLeading
        button.setAccessibilityLabel("Stamina")
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentSize = NSSize(width: StaminaLayout.popoverWidth, height: StaminaLayout.popoverHeight)
        // The SwiftUI tree is created lazily on the first open and released when the
        // popover closes, so an idle menu-bar app does not hold the whole panel in memory.
    }

    private func ensurePopoverContent() {
        guard popover.contentViewController == nil else { return }
        popover.contentViewController = NSHostingController(
            rootView: PopoverRootView(
                shell: shell,
                onOpenSettings: { [weak self] in self?.openSettingsFromPopover() },
                onInstallHelper: { [weak self] in self?.shell.installHelper() },
                onQuit: { [weak self] in self?.quit() }
            )
        )
    }

    func popoverDidClose(_ notification: Notification) {
        shell.fans.setUIActive("popover", false)
        // NSHostingController owns the SwiftUI view tree; drop it until the next open.
        popover.contentViewController = nil
        _ = malloc_zone_pressure_relief(nil, 0)
        ExternalDisplayLog.write("UI event: popover closed; hosting controller released; pressure relief called")
    }

    /// Command URL helpers for diagnostics and keyboard-driven tests.
    func showPopoverForCommand() {
        if !popover.isShown { togglePopover() }
    }

    func closePopoverForCommand() {
        if popover.isShown { popover.performClose(nil) }
    }

    private func observeModels() {
        Publishers.CombineLatest3(awake.$isActive, awake.$remainingSeconds, awake.$showCountdownInMenuBar)
            .receive(on: RunLoop.main)
            .sink { [weak self] isActive, remainingSeconds, showCountdown in
                self?.updateStatusItem(isActive: isActive, remainingSeconds: remainingSeconds, showCountdown: showCountdown)
            }
            .store(in: &cancellables)

        shell.$selectedModule
            .receive(on: RunLoop.main)
            .sink { [weak self] module in
                self?.popover.contentSize = NSSize(width: StaminaLayout.popoverWidth, height: StaminaLayout.popoverHeight)
                self?.shell.refreshAll()
                if self?.popover.isShown == true {
                    self?.shell.fans.setUIActive("popover", module == .fans)
                }
            }
            .store(in: &cancellables)
    }

    private func updateStatusItem(isActive: Bool, remainingSeconds: Int?, showCountdown: Bool) {
        guard let button = statusItem.button else { return }

        let image = StaminaBrand.menuBarImage()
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

        button.toolTip = isActive ? "Stamina — keeping the Mac awake" : "Stamina — idle"
        button.setAccessibilityLabel(isActive ? "Stamina, keeping the Mac awake" : "Stamina, idle")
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
        shell.refreshAll()
        ensurePopoverContent()
        shell.fans.setUIActive("popover", shell.selectedModule == .fans)
        guard let button = statusItem.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func openSettingsFromPopover() {
        popover.performClose(nil)
        let section: SettingsSection
        switch shell.selectedModule {
        case .awake: section = .awake
        case .charging: section = .charging
        case .fans: section = .fans
        }
        openSettings(section)
    }

    private func showContextMenu() {
        let menu = NSMenu(title: "Stamina")

        let toggleItem = NSMenuItem(
            title: awake.isActive ? "Stop Keeping Awake" : "Start Keeping Awake",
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
            if awake.isActive && awake.activeDurationID == option.id { item.state = .on }
            durationSubmenu.addItem(item)
        }
        let durationItem = NSMenuItem(title: "Keep Awake For", action: nil, keyEquivalent: "")
        durationItem.submenu = durationSubmenu
        menu.addItem(durationItem)

        menu.addItem(.separator())

        let displayItem = NSMenuItem(title: "Let the Display Sleep", action: #selector(menuToggleDisplaySleep), keyEquivalent: "")
        displayItem.target = self
        displayItem.state = awake.allowDisplaySleep ? .on : .off
        menu.addItem(displayItem)

        let lidItem = NSMenuItem(title: "Keep Awake With Lid Closed", action: #selector(menuToggleLidAwake), keyEquivalent: "")
        lidItem.target = self
        lidItem.state = awake.keepAwakeWithLidClosed ? .on : .off
        menu.addItem(lidItem)

        menu.addItem(.separator())

        let chargingSubmenu = NSMenu(title: "Charging")
        let limitItem = NSMenuItem(title: "Limit Charging", action: #selector(menuToggleChargeLimit), keyEquivalent: "")
        limitItem.target = self
        limitItem.state = shell.charge.enabled ? .on : .off
        chargingSubmenu.addItem(limitItem)
        let chargeInfo = NSMenuItem(title: shell.charge.statusTitle, action: nil, keyEquivalent: "")
        chargeInfo.isEnabled = false
        chargingSubmenu.addItem(chargeInfo)
        if shell.helperNeedsUpdate {
            let installItem = NSMenuItem(title: "Install Helper Update…", action: #selector(menuInstallHelper), keyEquivalent: "")
            installItem.target = self
            chargingSubmenu.addItem(installItem)
        }
        let chargingItem = NSMenuItem(title: "Charging", action: nil, keyEquivalent: "")
        chargingItem.submenu = chargingSubmenu
        menu.addItem(chargingItem)

        let fansSubmenu = NSMenu(title: "Fans")
        let autoItem = NSMenuItem(title: "Auto (system control)", action: #selector(menuFanAuto), keyEquivalent: "")
        autoItem.target = self
        autoItem.state = shell.fans.mode == .auto ? .on : .off
        fansSubmenu.addItem(autoItem)
        let manualItem = NSMenuItem(title: "Set Manual Target (\(shell.fans.targetRPM) rpm)", action: #selector(menuFanManual), keyEquivalent: "")
        manualItem.target = self
        manualItem.state = shell.fans.mode == .manual ? .on : .off
        manualItem.isEnabled = shell.fans.helperReady && !shell.fans.fans.isEmpty
        fansSubmenu.addItem(manualItem)
        let fansItem = NSMenuItem(title: "Fans", action: nil, keyEquivalent: "")
        fansItem.submenu = fansSubmenu
        menu.addItem(fansItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let aboutItem = NSMenuItem(title: "About Stamina", action: #selector(menuOpenAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Stamina", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuToggleSession() { awake.toggle() }
    @objc private func menuStartDuration(_ sender: NSMenuItem) { if let id = sender.representedObject as? String { awake.start(durationID: id) } }
    @objc private func menuToggleDisplaySleep() { awake.setAllowDisplaySleep(!awake.allowDisplaySleep) }
    @objc private func menuToggleLidAwake() { awake.setKeepAwakeWithLidClosed(!awake.keepAwakeWithLidClosed) }
    @objc private func menuToggleChargeLimit() { shell.charge.setEnabled(!shell.charge.enabled) }
    @objc private func menuInstallHelper() { shell.installHelper() }
    @objc private func menuFanAuto() { shell.fans.applyAuto() }
    @objc private func menuFanManual() { shell.fans.applyManualTarget() }
    @objc private func menuOpenSettings() { openSettings(.general) }
    @objc private func menuOpenAbout() { openAbout() }
    @objc private func menuQuit() { quit() }
}
