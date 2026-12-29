import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var shell: AppShell!
    private var statusController: StatusBarController!
    private var uiLauncher: UILauncher!

    func applicationDidFinishLaunching(_ notification: Notification) {
        shell = AppShell()
        uiLauncher = UILauncher(shell: shell)
        statusController = StatusBarController(
            shell: shell,
            uiLauncher: uiLauncher,
            openSettings: { [weak self] section in self?.uiLauncher.showSettings(section) },
            openAbout: { [weak self] in self?.uiLauncher.showSettings(.about) },
            quit: { SystemActions.quit() }
        )

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleDistributedCommand(_:)),
            name: StaminaConstants.commandNotification,
            object: nil
        )

        shell.awake.applyLaunchAtLoginDefaultIfNeeded()
        if shell.awake.autoStartOnLaunch {
            shell.awake.start()
        }
        shell.refreshAll()
        uiLauncher.showLaunchIntro()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        uiLauncher.shutdown()
        shell.externalDisplay.shutdown()
        shell.awake.stop()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls { handleURL(url) }
    }

    @objc private func handleDistributedCommand(_ notification: Notification) {
        guard let command = notification.object as? String else { return }
        handleCommandString(command)
    }

    private func settingsSection(for raw: String?) -> SettingsSection {
        switch raw?.lowercased() {
        case "awake", "behavior": return .awake
        case "charging": return .charging
        case "fans": return .fans
        case "about": return .about
        default: return .general
        }
    }

    private func handleURL(_ url: URL) {
        guard url.scheme?.lowercased() == "stamina" else { return }
        let action = (url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))).lowercased()
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = components?.queryItems ?? []
        func value(_ name: String) -> String? { items.first(where: { $0.name == name })?.value }

        switch action {
        case "start": shell.awake.start(durationID: value("duration"))
        case "stop": shell.awake.stop()
        case "toggle": shell.awake.toggle()
        case "settings": uiLauncher.showSettings(settingsSection(for: value("tab")))
        case "display": if let raw = value("value") { shell.awake.setAllowDisplaySleep(raw == "on" || raw == "true") }
        case "external": if let raw = value("value") { shell.externalDisplay.setEnabled(raw == "on" || raw == "true") }
        case "lid": if let raw = value("value") { shell.awake.setKeepAwakeWithLidClosed(raw == "on" || raw == "true") }
        case "charge": if let raw = value("value") { shell.charge.setEnabled(raw == "on" || raw == "true") }
        case "charge-stop": if let raw = value("value"), let v = Int(raw) { shell.charge.setStopPercent(v) }
        case "charge-resume": if let raw = value("value"), let v = Int(raw) { shell.charge.setResumePercent(v) }
        case "fan":
            if let raw = value("value") {
                if raw.lowercased() == "auto" { shell.fans.applyAuto() }
                else if let rpm = Int(raw) { shell.fans.setTargetRPM(rpm); shell.fans.applyManualTarget() }
            }
        case "module":
            if let raw = value("value"), let module = ModuleID(rawValue: raw) { shell.selectedModule = module }
        case "close-settings": uiLauncher.closeSettings()
        case "popover": uiLauncher.showPopover()
        case "close-popover": uiLauncher.closePopover()
        case "install-helper": shell.installHelper()
        case "refresh": shell.refreshAll()
        case "intro": uiLauncher.showLaunchIntro()
        case "quit": SystemActions.quit()
        default: break
        }
    }

    private func handleCommandString(_ command: String) {
        let parts = command.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard let name = parts.first?.lowercased() else { return }
        let argument = parts.count > 1 ? parts[1] : nil

        switch name {
        case "start": shell.awake.start(durationID: argument)
        case "stop": shell.awake.stop()
        case "toggle": shell.awake.toggle()
        case "settings": uiLauncher.showSettings(settingsSection(for: argument))
        case "display": if let argument = argument { shell.awake.setAllowDisplaySleep(argument == "on" || argument == "true") }
        case "external": if let argument = argument { shell.externalDisplay.setEnabled(argument == "on" || argument == "true") }
        case "lid": if let argument = argument { shell.awake.setKeepAwakeWithLidClosed(argument == "on" || argument == "true") }
        case "charge": if let argument = argument { shell.charge.setEnabled(argument == "on" || argument == "true") }
        case "charge-stop": if let argument = argument, let v = Int(argument) { shell.charge.setStopPercent(v) }
        case "charge-resume": if let argument = argument, let v = Int(argument) { shell.charge.setResumePercent(v) }
        case "fan":
            if let argument = argument {
                if argument.lowercased() == "auto" { shell.fans.applyAuto() }
                else if let rpm = Int(argument) { shell.fans.setTargetRPM(rpm); shell.fans.applyManualTarget() }
            }
        case "module":
            if let argument = argument, let module = ModuleID(rawValue: argument) { shell.selectedModule = module }
        case "close-settings": uiLauncher.closeSettings()
        case "popover": uiLauncher.showPopover()
        case "close-popover": uiLauncher.closePopover()
        case "install-helper": shell.installHelper()
        case "refresh": shell.refreshAll()
        case "intro": uiLauncher.showLaunchIntro()
        case "quit": SystemActions.quit()
        default: break
        }
    }
}
