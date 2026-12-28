import Foundation
import Combine
import AppKit

enum ModuleID: String, CaseIterable, Identifiable {
    case awake
    case charging
    case fans

    var id: String { rawValue }

    var title: String {
        switch self {
        case .awake: return "Awake"
        case .charging: return "Charging"
        case .fans: return "Fans"
        }
    }

    var symbolName: String {
        switch self {
        case .awake: return "sun.max"
        case .charging: return "battery.75"
        case .fans: return "fan"
        }
    }
}

/// The app shell: owns shared services and the three core modules.
@MainActor
final class AppShell: ObservableObject {
    let helper: HelperClient
    let awake: AwakeModule
    let charge: ChargeModule
    let fans: FanModule
    let externalDisplay: ExternalDisplayMode
    let modules: [ModuleID] = [.awake, .charging, .fans]

    @Published var selectedModule: ModuleID = .awake
    @Published var selectedSettingsSection: SettingsSection = .general
    @Published private(set) var helperVersion: Int?
    @Published private(set) var helperNeedsUpdate = false
    @Published private(set) var helperInstallMessage: String?

    private var versionCheckInFlight = false

    init(defaults: UserDefaults = .standard, helper: HelperClient = HelperClient()) {
        LegacyMigration.migrateDefaultsIfNeeded(into: defaults)
        LegacyMigration.removeLegacyLoginAgentIfNeeded()

        self.helper = helper
        awake = AwakeModule(defaults: defaults, lidController: helper)
        charge = ChargeModule(defaults: defaults, helper: helper)
        fans = FanModule(defaults: defaults, helper: helper)
        externalDisplay = ExternalDisplayMode(defaults: defaults)

        helper.addInvalidationHandler { [weak self] in
            Task { @MainActor in
                guard let self = self else { return }
                self.helperVersion = nil
                self.helperNeedsUpdate = true
            }
        }
        refreshHelperVersion()
    }

    func refreshHelperVersion() {
        guard !versionCheckInFlight else { return }
        versionCheckInFlight = true
        helper.version { [weak self] version in
            guard let self = self else { return }
            self.versionCheckInFlight = false
            self.helperVersion = version
            self.helperNeedsUpdate = (version ?? 0) < StaminaHelperConstants.helperVersion
        }
    }

    /// Called when the popover or settings opens.
    func refreshAll() {
        awake.refreshSystemState()
        charge.refreshNow()
        fans.refreshNow()
        refreshHelperVersion()
    }

    /// Install/update the shared root helper (one admin approval); then refresh.
    func installHelper(completion: @escaping () -> Void = {}) {
        LidHelperInstaller.install { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success:
                self.helperInstallMessage = nil
                self.refreshHelperVersion()
                self.awake.refreshSystemState()
                self.charge.refreshNow()
                self.fans.refreshNow()
                completion()
            case .failure(let error):
                self.helperInstallMessage = error.message
                completion()
            }
        }
    }
}
