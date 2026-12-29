import Foundation
import Combine

/// Coupling between the headless business process and the transient SwiftUI UI process.
/// The business process owns all state; the UI process is a mirror that renders a snapshot
/// and sends commands back. Closing both UI windows exits the helper, releasing SwiftUI.
enum UIBridge {
    static let stateNotification = Notification.Name("com.greatyingzi.stamina.ui-state")
    static let commandNotification = Notification.Name("com.greatyingzi.stamina.ui-command")
    static var isMirror = false

    static let snapshotURL: URL = {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Stamina", isDirectory: true)
        return dir.appendingPathComponent("ui-state.json")
    }()

    static func commandPayload(_ name: String, _ args: [String: Any] = [:]) -> Data? {
        try? JSONSerialization.data(withJSONObject: ["name": name, "args": args])
    }

    static func send(_ name: String, _ args: [String: Any] = [:]) {
        guard isMirror else { return }
        guard let data = commandPayload(name, args) else { return }
        ExternalDisplayLog.write("UI command \(name) args=\(String(describing: args))")
        DistributedNotificationCenter.default().postNotificationName(
            commandNotification, object: nil, userInfo: ["payload": data], deliverImmediately: true
        )
    }

    static func writeSnapshot(_ snapshot: UISnapshot) {
        let dir = snapshotURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: snapshotURL, options: .atomic)
        DistributedNotificationCenter.default().postNotificationName(
            stateNotification, object: nil, userInfo: [:], deliverImmediately: true
        )
    }

    static func readSnapshotData() -> Data? {
        try? Data(contentsOf: snapshotURL)
    }

    static func readSnapshot() -> UISnapshot? {
        guard let data = readSnapshotData() else { return nil }
        return try? JSONDecoder().decode(UISnapshot.self, from: data)
    }

    static func command(from userInfo: [AnyHashable: Any]?) -> (name: String, args: [String: Any])? {
        guard let data = userInfo?["payload"] as? Data,
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let name = object["name"] as? String else { return nil }
        let args = object["args"] as? [String: Any] ?? [:]
        return (name, args)
    }
}

struct UISnapshot: Codable {
    var awake: UIAwakeSnapshot
    var charge: UIChargeSnapshot
    var fans: UIFanSnapshot
    var external: UIExternalSnapshot
    var shell: UIShellSnapshot
}

struct UIAwakeSnapshot: Codable {
    var isActive: Bool
    var endDate: Date?
    var activeDurationID: String?
    var remainingSeconds: Int?
    var batteryPercent: Int?
    var isCharging: Bool
    var isOnBattery: Bool
    var allowDisplaySleep: Bool
    var showCountdownInMenuBar: Bool
    var autoStartOnLaunch: Bool
    var defaultDurationID: String
    var stopAtLowBattery: Bool
    var lowBatteryThreshold: Int
    var keepAwakeWithLidClosed: Bool
    var launchAtLogin: Bool
    var loginItemMessage: String?
    var lidLeaseActive: Bool
    var lidHelperAvailable: Bool?
    var lidHelperInstalling: Bool
    var lidHelperMessage: String?
}

struct UIChargeSnapshot: Codable {
    var enabled: Bool
    var stopPercent: Int
    var resumePercent: Int
    var batteryPercent: Int?
    var isOnBattery: Bool
    var isCharging: Bool
    var statusKind: String
    var statusMessage: String?
    var helperReady: Bool
    var helperVersion: Int?
    var helperMessage: String?
    var leaseActive: Bool
    var alDenteRunning: Bool
    var lastTransition: String
}

struct UIFanSnapshot: Codable {
    var fans: [FanInfo]
    var modeManual: Bool
    var targetRPM: Int
    var helperReady: Bool
    var helperMessage: String?
    var errorMessage: String?
    var busy: Bool
    var lastUpdated: Date?
}

struct UIExternalSnapshot: Codable {
    var enabled: Bool
    var supported: Bool
    var hasExternalDisplay: Bool
    var builtInConnected: Bool
    var externalDisplayCount: Int
    var activeDisplayCount: Int
    var lastMessage: String?
}

struct UIShellSnapshot: Codable {
    var helperVersion: Int?
    var helperNeedsUpdate: Bool
    var helperInstallMessage: String?
}

extension UIBridge {
    static func chargeStatusKey(_ status: ChargeModule.Status) -> (String, String?) {
        switch status {
        case .off: return ("off", nil)
        case .starting: return ("starting", nil)
        case .inactiveBattery: return ("inactiveBattery", nil)
        case .charging: return ("charging", nil)
        case .holding: return ("holding", nil)
        case .discharging: return ("discharging", nil)
        case .needsHelper: return ("needsHelper", nil)
        case .unsupported: return ("unsupported", nil)
        case .error(let message): return ("error", message)
        }
    }
}

extension AppShell {
    func makeUISnapshot() -> UISnapshot {
        let status = UIBridge.chargeStatusKey(charge.status)
        return UISnapshot(
            awake: UIAwakeSnapshot(
                isActive: awake.isActive,
                endDate: awake.endDate,
                activeDurationID: awake.activeDurationID,
                remainingSeconds: awake.remainingSeconds,
                batteryPercent: awake.batteryPercent,
                isCharging: awake.isCharging,
                isOnBattery: awake.isOnBattery,
                allowDisplaySleep: awake.allowDisplaySleep,
                showCountdownInMenuBar: awake.showCountdownInMenuBar,
                autoStartOnLaunch: awake.autoStartOnLaunch,
                defaultDurationID: awake.defaultDurationID,
                stopAtLowBattery: awake.stopAtLowBattery,
                lowBatteryThreshold: awake.lowBatteryThreshold,
                keepAwakeWithLidClosed: awake.keepAwakeWithLidClosed,
                launchAtLogin: awake.launchAtLogin,
                loginItemMessage: awake.loginItemMessage,
                lidLeaseActive: awake.lidLeaseActive,
                lidHelperAvailable: awake.lidHelperAvailable,
                lidHelperInstalling: awake.lidHelperInstalling,
                lidHelperMessage: awake.lidHelperMessage
            ),
            charge: UIChargeSnapshot(
                enabled: charge.enabled,
                stopPercent: charge.stopPercent,
                resumePercent: charge.resumePercent,
                batteryPercent: charge.batteryPercent,
                isOnBattery: charge.isOnBattery,
                isCharging: charge.isCharging,
                statusKind: status.0,
                statusMessage: status.1,
                helperReady: charge.helperReady,
                helperVersion: charge.helperVersion,
                helperMessage: charge.helperMessage,
                leaseActive: charge.leaseActive,
                alDenteRunning: charge.alDenteRunning,
                lastTransition: charge.lastTransition
            ),
            fans: UIFanSnapshot(
                fans: fans.fans,
                modeManual: fans.mode == .manual,
                targetRPM: fans.targetRPM,
                helperReady: fans.helperReady,
                helperMessage: fans.helperMessage,
                errorMessage: fans.errorMessage,
                busy: fans.busy,
                lastUpdated: fans.lastUpdated
            ),
            external: UIExternalSnapshot(
                enabled: externalDisplay.enabled,
                supported: externalDisplay.supported,
                hasExternalDisplay: externalDisplay.hasExternalDisplay,
                builtInConnected: externalDisplay.builtInConnected,
                externalDisplayCount: externalDisplay.externalDisplayCount,
                activeDisplayCount: externalDisplay.activeDisplayCount,
                lastMessage: externalDisplay.lastMessage
            ),
            shell: UIShellSnapshot(
                helperVersion: helperVersion,
                helperNeedsUpdate: helperNeedsUpdate,
                helperInstallMessage: helperInstallMessage
            )
        )
    }
}
