import Foundation
import AppKit
import Combine

/// Owns the transient UI helper processes. The main process keeps all business state and
/// sends snapshots; helpers render and return commands. Each helper exits with its window,
/// so SwiftUI/SwiftUICore/AttributeGraph and window GPU layers are gone afterwards.
@MainActor
final class UILauncher {
    private let shell: AppShell
    private var popoverProcess: Process?
    private var settingsProcess: Process?
    private var introProcess: Process?
    private var snapshotScheduled = false
    private var observers: [NSObjectProtocol] = []
    private var cancellables = Set<AnyCancellable>()

    init(shell: AppShell) {
        self.shell = shell
        let changes: [AnyPublisher<Void, Never>] = [
            shell.objectWillChange.eraseToAnyPublisher(),
            shell.awake.objectWillChange.eraseToAnyPublisher(),
            shell.charge.objectWillChange.eraseToAnyPublisher(),
            shell.fans.objectWillChange.eraseToAnyPublisher(),
            shell.externalDisplay.objectWillChange.eraseToAnyPublisher()
        ]
        Publishers.MergeMany(changes)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.scheduleSnapshot() }
            .store(in: &cancellables)

        let center = DistributedNotificationCenter.default()
        observers.append(center.addObserver(forName: UIBridge.commandNotification, object: nil, queue: .main) { [weak self] notification in
            guard let self, let parsed = UIBridge.command(from: notification.userInfo) else { return }
            Task { @MainActor in self.handleUIMessage(name: parsed.name, args: parsed.args) }
        })
    }

    private var hasUI: Bool { popoverProcess != nil || settingsProcess != nil || introProcess != nil }

    // MARK: - Snapshot fan-out

    private func writeSnapshotNow() {
        UIBridge.writeSnapshot(shell.makeUISnapshot())
    }

    private func scheduleSnapshot() {
        guard hasUI, !snapshotScheduled else { return }
        snapshotScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.snapshotScheduled = false
                if self.hasUI { self.writeSnapshotNow() }
            }
        }
    }

    // MARK: - Popover process

    func togglePopover(anchor: CGRect) {
        closeIntro()
        if let process = popoverProcess, process.isRunning {
            process.terminate()
            popoverProcess = nil
            shell.fans.setUIActive("popover", false)
            return
        }
        shell.refreshAll()
        let anchorString = "\(Int(anchor.minX)),\(Int(anchor.minY)),\(Int(anchor.width)),\(Int(anchor.height))"
        writeSnapshotNow()
        if let process = launch(mode: "popover", value: anchorString) {
            popoverProcess = process
            shell.fans.setUIActive("popover", true)
            process.terminationHandler = { [weak self] proc in
                Task { @MainActor in self?.popoverEnded(proc) }
            }
        }
    }

    private func popoverEnded(_ proc: Process) {
        guard popoverProcess === proc else { return }
        popoverProcess = nil
        shell.fans.setUIActive("popover", false)
    }

    func showPopover() {
        if popoverProcess?.isRunning == true { return }
        togglePopover(anchor: CGRect(x: 0, y: 0, width: 0, height: 0))
    }

    func closePopover() {
        if let process = popoverProcess, process.isRunning { process.terminate() }
        popoverProcess = nil
        shell.fans.setUIActive("popover", false)
    }

    // MARK: - Launch intro process

    /// Brief launch animation shown in its own tiny borderless panel. It does not read
    /// any business state and terminates itself; closing it is always safe.
    func showLaunchIntro() {
        closePopover()
        closeSettings()
        if let process = introProcess, process.isRunning { process.terminate() }
        introProcess = nil
        writeSnapshotNow()
        if let process = launch(mode: "intro", value: "") {
            introProcess = process
            process.terminationHandler = { [weak self] proc in
                Task { @MainActor in self?.introEnded(proc) }
            }
        }
    }

    private func introEnded(_ proc: Process) {
        guard introProcess === proc else { return }
        introProcess = nil
    }

    func closeIntro() {
        if let process = introProcess, process.isRunning { process.terminate() }
        introProcess = nil
    }

    // MARK: - Settings process

    func showSettings(_ section: SettingsSection) {
        closeIntro()
        closePopover()
        if let process = settingsProcess, process.isRunning { process.terminate() }
        settingsProcess = nil
        shell.refreshAll()
        writeSnapshotNow()
        if let process = launch(mode: "settings", value: section.rawValue) {
            settingsProcess = process
            shell.fans.setUIActive("settings", true)
            process.terminationHandler = { [weak self] proc in
                Task { @MainActor in self?.settingsEnded(proc) }
            }
        }
    }

    private func settingsEnded(_ proc: Process) {
        guard settingsProcess === proc else { return }
        settingsProcess = nil
        shell.fans.setUIActive("settings", false)
    }

    func closeSettings() {
        if let process = settingsProcess, process.isRunning { process.terminate() }
        settingsProcess = nil
        shell.fans.setUIActive("settings", false)
    }

    // MARK: - Process lifecycle

    private func launch(mode: String, value: String) -> Process? {
        let executable = Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0])
        let process = Process()
        process.executableURL = executable
        process.arguments = ["--ui-helper", mode, value]
        var environment = ProcessInfo.processInfo.environment
        environment["STAMINA_UI_HELPER"] = "1"
        process.environment = environment
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            return process
        } catch {
            UIBridge.writeSnapshot(shell.makeUISnapshot()) // keep last state for diagnostics
            return nil
        }
    }

    func shutdown() {
        closeIntro()
        closePopover()
        closeSettings()
        for observer in observers { DistributedNotificationCenter.default().removeObserver(observer) }
        observers.removeAll()
        cancellables.removeAll()
    }

    // MARK: - Commands from the UI helper

    private func bool(_ args: [String: Any], _ key: String) -> Bool {
        (args[key] as? Bool) ?? ((args[key] as? NSNumber)?.boolValue ?? false)
    }

    private func int(_ args: [String: Any], _ key: String) -> Int? {
        if let v = args[key] as? Int { return v }
        if let n = args[key] as? NSNumber { return n.intValue }
        return nil
    }

    private func string(_ args: [String: Any], _ key: String) -> String? {
        args[key] as? String
    }

    private func handleUIMessage(name: String, args: [String: Any]) {
        switch name {
        case "ui.open-settings":
            let module = string(args, "module") ?? "awake"
            let section: SettingsSection
            switch module {
            case "charging": section = .charging
            case "fans": section = .fans
            default: section = .awake
            }
            showSettings(section)
        case "quit":
            SystemActions.quit()
        default:
            applyUICommand(name: name, args: args)
        }
    }

    private func applyUICommand(name: String, args: [String: Any]) {
        switch name {
        case "awake.start": shell.awake.start(durationID: string(args, "durationID"))
        case "awake.stop": shell.awake.stop()
        case "awake.toggle": shell.awake.toggle()
        case "awake.setAllowDisplaySleep": shell.awake.setAllowDisplaySleep(bool(args, "value"))
        case "awake.setKeepAwakeWithLidClosed": shell.awake.setKeepAwakeWithLidClosed(bool(args, "value"))
        case "awake.setShowCountdownInMenuBar": shell.awake.setShowCountdownInMenuBar(bool(args, "value"))
        case "awake.setAutoStartOnLaunch": shell.awake.setAutoStartOnLaunch(bool(args, "value"))
        case "awake.setDefaultDurationID": if let v = string(args, "id") { shell.awake.setDefaultDurationID(v) }
        case "awake.setStopAtLowBattery": shell.awake.setStopAtLowBattery(bool(args, "value"))
        case "awake.setLowBatteryThreshold": if let v = int(args, "value") { shell.awake.setLowBatteryThreshold(v) }
        case "awake.setLaunchAtLogin": shell.awake.setLaunchAtLogin(bool(args, "value"))
        case "awake.installLidHelper": shell.awake.installLidHelper()
        case "awake.refreshLidHelperStatus": shell.awake.refreshLidHelperStatus()
        case "awake.openLoginItemsSettings": shell.awake.openLoginItemsSettings()
        case "charge.setEnabled": shell.charge.setEnabled(bool(args, "value"))
        case "charge.setStopPercent": if let v = int(args, "value") { shell.charge.setStopPercent(v) }
        case "charge.setResumePercent": if let v = int(args, "value") { shell.charge.setResumePercent(v) }
        case "charge.refresh": shell.charge.refreshNow()
        case "fans.setTargetRPM": if let v = int(args, "value") { shell.fans.setTargetRPM(v) }
        case "fans.applyAuto": shell.fans.applyAuto()
        case "fans.applyManualTarget": shell.fans.applyManualTarget()
        case "fans.refresh": shell.fans.refreshNow()
        case "external.setEnabled": shell.externalDisplay.setEnabled(bool(args, "value"))
        case "helper.install": shell.installHelper()
        case "refresh": shell.refreshAll()
        default: break
        }
    }
}
