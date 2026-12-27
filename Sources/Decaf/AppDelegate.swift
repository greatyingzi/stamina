import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel!
    private var statusController: StatusBarController!
    private var settingsWindow: SettingsWindowController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        model = AppModel()
        settingsWindow = SettingsWindowController(model: model)
        statusController = StatusBarController(
            model: model,
            openSettings: { [weak self] in self?.settingsWindow.show(tab: .general) },
            openAbout: { [weak self] in self?.settingsWindow.show(tab: .about) },
            quit: { SystemActions.quit() }
        )

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleDistributedCommand(_:)),
            name: DecafConstants.commandNotification,
            object: nil
        )

        model.applyLaunchAtLoginDefaultIfNeeded()
        if model.autoStartOnLaunch {
            model.start()
        }
        model.refreshLidHelperStatus()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.stop()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            handleURL(url)
        }
    }

    @objc private func handleDistributedCommand(_ notification: Notification) {
        guard let command = notification.object as? String else { return }
        handleCommandString(command)
    }

    private func handleURL(_ url: URL) {
        guard url.scheme?.lowercased() == "decaf" else { return }
        let action = (url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))).lowercased()
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = components?.queryItems ?? []
        func value(_ name: String) -> String? {
            items.first(where: { $0.name == name })?.value
        }

        switch action {
        case "start":
            model.start(durationID: value("duration"))
        case "stop":
            model.stop()
        case "toggle":
            model.toggle()
        case "settings":
            if let raw = value("tab"), let tab = SettingsTab(rawValue: raw) {
                settingsWindow.show(tab: tab)
            } else {
                settingsWindow.show(tab: .general)
            }
        case "display":
            if let raw = value("value") {
                model.setAllowDisplaySleep(raw == "on" || raw == "true")
            }
        case "lid":
            if let raw = value("value") {
                model.setKeepAwakeWithLidClosed(raw == "on" || raw == "true")
            }
        case "install-helper":
            model.installLidHelper()
        case "refresh":
            model.refreshSystemState()
        case "quit":
            SystemActions.quit()
        default:
            break
        }
    }

    private func handleCommandString(_ command: String) {
        let parts = command.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard let name = parts.first?.lowercased() else { return }
        let argument = parts.count > 1 ? parts[1] : nil

        switch name {
        case "start":
            model.start(durationID: argument)
        case "stop":
            model.stop()
        case "toggle":
            model.toggle()
        case "settings":
            let tab = argument.flatMap(SettingsTab.init(rawValue:)) ?? .general
            settingsWindow.show(tab: tab)
        case "display":
            if let argument = argument {
                model.setAllowDisplaySleep(argument == "on" || argument == "true")
            }
        case "lid":
            if let argument = argument {
                model.setKeepAwakeWithLidClosed(argument == "on" || argument == "true")
            }
        case "install-helper":
            model.installLidHelper()
        case "refresh":
            model.refreshSystemState()
        case "quit":
            SystemActions.quit()
        default:
            break
        }
    }
}
