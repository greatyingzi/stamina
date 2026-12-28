import Foundation
import Combine
import IOKit.ps
import ServiceManagement

enum SettingsTab: String, CaseIterable, Identifiable, Hashable {
    case general, behavior, about
    var id: String { rawValue }
}

@MainActor
final class AwakeModule: ObservableObject {

    private enum Keys {
        static let allowDisplaySleep = "allowDisplaySleep"
        static let showCountdownInMenuBar = "showCountdownInMenuBar"
        static let autoStartOnLaunch = "autoStartOnLaunch"
        static let defaultDurationID = "defaultDurationID"
        static let stopAtLowBattery = "stopAtLowBattery"
        static let lowBatteryThreshold = "lowBatteryThreshold"
        static let keepAwakeWithLidClosed = "keepAwakeWithLidClosed"
        static let launchAtLoginPreference = "launchAtLoginPreference"
    }

    struct BatteryReading {
        let percent: Int
        let charging: Bool
        let onBattery: Bool
    }

    private let defaults: UserDefaults
    private let assertions = SleepAssertionController()
    private let lidController: LidAwakeControlling
    private var timer: Timer?
    private var ticks = 0
    private var lastBatteryCheck = Date.distantPast
    private var lastLidCheck = Date.distantPast
    private var launchAtLoginPreference: Bool

    @Published private(set) var isActive = false
    @Published private(set) var endDate: Date?
    @Published private(set) var activeDurationID: String?
    @Published private(set) var remainingSeconds: Int?
    @Published private(set) var batteryPercent: Int?
    @Published private(set) var isCharging = false
    @Published private(set) var isOnBattery = false

    @Published private(set) var allowDisplaySleep: Bool
    @Published private(set) var showCountdownInMenuBar: Bool
    @Published private(set) var autoStartOnLaunch: Bool
    @Published private(set) var defaultDurationID: String
    @Published private(set) var stopAtLowBattery: Bool
    @Published private(set) var lowBatteryThreshold: Int
    @Published private(set) var keepAwakeWithLidClosed: Bool

    @Published private(set) var launchAtLogin: Bool
    @Published private(set) var loginItemMessage: String?
    @Published private(set) var lidLeaseActive = false
    @Published private(set) var lidHelperAvailable: Bool?
    @Published private(set) var lidHelperInstalling = false
    @Published private(set) var lidHelperMessage: String?

    @Published var selectedSettingsTab: SettingsTab = .general

    init(defaults: UserDefaults = .standard, lidController: LidAwakeControlling = HelperClient()) {
        self.defaults = defaults
        self.lidController = lidController

        self.allowDisplaySleep = defaults.object(forKey: Keys.allowDisplaySleep) as? Bool ?? true
        self.showCountdownInMenuBar = defaults.object(forKey: Keys.showCountdownInMenuBar) as? Bool ?? true
        self.autoStartOnLaunch = defaults.object(forKey: Keys.autoStartOnLaunch) as? Bool ?? true
        self.defaultDurationID = DurationOption.option(for: defaults.string(forKey: Keys.defaultDurationID) ?? "indefinite").id
        self.stopAtLowBattery = defaults.object(forKey: Keys.stopAtLowBattery) as? Bool ?? true
        self.lowBatteryThreshold = min(80, max(5, defaults.object(forKey: Keys.lowBatteryThreshold) as? Int ?? 20))
        self.keepAwakeWithLidClosed = defaults.object(forKey: Keys.keepAwakeWithLidClosed) as? Bool ?? true
        self.launchAtLoginPreference = defaults.object(forKey: Keys.launchAtLoginPreference) as? Bool ?? true
        self.launchAtLogin = LoginItemManager.isEnabled

        if !UIBridge.isMirror { self.updateBattery() }

        if !UIBridge.isMirror, let client = lidController as? HelperClient {
            client.addInvalidationHandler { [weak self] in
                Task { @MainActor in
                    guard let self = self else { return }
                    self.lidLeaseActive = false
                    self.lidHelperAvailable = false
                    if self.lidHelperMessage == nil {
                        self.lidHelperMessage = "Lid helper is not running."
                    }
                }
            }
        }
    }

    /// Test/diagnostic seam: number of IOPMAssertion IDs currently held.
    var activeAssertionCount: Int { assertions.count }

    // MARK: - Session

    func start(durationID: String? = nil) {
        if UIBridge.isMirror { UIBridge.send("awake.start", ["durationID": durationID ?? NSNull()]); return }
        let option = DurationOption.option(for: durationID ?? defaultDurationID)
        activeDurationID = option.id

        if let seconds = option.seconds {
            endDate = Date().addingTimeInterval(seconds)
            remainingSeconds = Int(seconds.rounded(.up))
        } else {
            endDate = nil
            remainingSeconds = nil
        }

        isActive = true
        assertions.activate(allowDisplaySleep: allowDisplaySleep, preventLidSleep: keepAwakeWithLidClosed)
        updateBattery()
        checkLowBattery()
        guard isActive else { return }

        startTimer()
        lastLidCheck = Date()
        acquireLidLeaseIfNeeded()
    }

    func stop() {
        if UIBridge.isMirror { UIBridge.send("awake.stop"); return }
        guard isActive else { return }
        isActive = false
        endDate = nil
        remainingSeconds = nil
        activeDurationID = nil
        assertions.release()
        releaseLidLease()
        stopTimer()
    }

    func toggle() {
        if UIBridge.isMirror { UIBridge.send("awake.toggle"); return }
        if isActive { stop() } else { start() }
    }

    private func startTimer() {
        timer?.invalidate()
        let interval: TimeInterval = endDate == nil ? 15.0 : 1.0
        let newTimer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        newTimer.tolerance = 0.1
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
        ticks = 0
        lastBatteryCheck = Date()
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard isActive else {
            stopTimer()
            return
        }

        if let endDate = endDate {
            let remaining = Int(max(0, endDate.timeIntervalSinceNow).rounded(.up))
            if remaining != remainingSeconds {
                remainingSeconds = remaining
            }
            if remaining <= 0 {
                stop()
                return
            }
        }

        ticks += 1
        let now = Date()

        if stopAtLowBattery && now.timeIntervalSince(lastBatteryCheck) >= 15 {
            lastBatteryCheck = now
            updateBattery()
            checkLowBattery()
            if !isActive { return }
        }

        if keepAwakeWithLidClosed && now.timeIntervalSince(lastLidCheck) >= 15 {
            lastLidCheck = now
            // Re-assert the lease: a helper restart can silently lose its in-memory lease set
            // while the NSXPC connection object survives and reconnects on demand.
            acquireLidLeaseIfNeeded(force: true)
        }
    }

    private func checkLowBattery() {
        guard isActive, stopAtLowBattery, isOnBattery, !isCharging, let percent = batteryPercent else { return }
        if percent <= lowBatteryThreshold {
            stop()
        }
    }

    // MARK: - Lid protection (privileged helper)

    private func acquireLidLeaseIfNeeded(force: Bool = false) {
        guard isActive, keepAwakeWithLidClosed, (force || !lidLeaseActive) else { return }
        lidController.acquire { [weak self] ok in
            guard let self = self else { return }
            if ok && self.isActive && self.keepAwakeWithLidClosed {
                self.lidLeaseActive = true
                self.lidHelperAvailable = true
                if self.lidHelperMessage == "Lid helper is not running." {
                    self.lidHelperMessage = nil
                }
            } else {
                self.lidLeaseActive = false
                if ok {
                    self.lidController.release { _ in }
                }
                if !ok && self.lidHelperAvailable == nil {
                    self.lidHelperAvailable = false
                }
            }
        }
    }

    /// Always safe to call: releasing a non-existent lease is a no-op in the helper.
    private func releaseLidLease() {
        lidLeaseActive = false
        lidController.release { [weak self] _ in
            self?.lidLeaseActive = false
        }
    }

    func refreshLidHelperStatus() {
        if UIBridge.isMirror { return }
        lidController.ping { [weak self] ok in
            guard let self = self else { return }
            self.lidHelperAvailable = ok
            if ok {
                if self.lidHelperMessage == "Lid helper is not running." {
                    self.lidHelperMessage = nil
                }
                if self.isActive && self.keepAwakeWithLidClosed {
                    self.acquireLidLeaseIfNeeded(force: true)
                }
            } else if self.lidHelperMessage == nil || self.lidHelperMessage == "Lid helper is not running." {
                self.lidHelperMessage = "Lid helper is not running."
            }
        }
    }

    func installLidHelper() {
        if UIBridge.isMirror { UIBridge.send("awake.installLidHelper"); return }
        guard !lidHelperInstalling else { return }
        lidHelperInstalling = true
        lidHelperMessage = nil
        LidHelperInstaller.install { [weak self] result in
            guard let self = self else { return }
            self.lidHelperInstalling = false
            switch result {
            case .success:
                self.lidHelperMessage = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                    self?.refreshLidHelperStatus()
                }
            case .failure(let error):
                self.lidHelperMessage = error.message
            }
        }
    }

    // MARK: - Settings

    func setAllowDisplaySleep(_ value: Bool) {
        if UIBridge.isMirror { UIBridge.send("awake.setAllowDisplaySleep", ["value": value]); return }
        guard value != allowDisplaySleep else { return }
        allowDisplaySleep = value
        defaults.set(value, forKey: Keys.allowDisplaySleep)
        if isActive {
            assertions.activate(allowDisplaySleep: value, preventLidSleep: keepAwakeWithLidClosed)
        }
    }

    func setKeepAwakeWithLidClosed(_ value: Bool) {
        if UIBridge.isMirror { UIBridge.send("awake.setKeepAwakeWithLidClosed", ["value": value]); return }
        guard value != keepAwakeWithLidClosed else { return }
        keepAwakeWithLidClosed = value
        defaults.set(value, forKey: Keys.keepAwakeWithLidClosed)
        if isActive {
            assertions.activate(allowDisplaySleep: allowDisplaySleep, preventLidSleep: value)
            if value {
                acquireLidLeaseIfNeeded()
            } else {
                releaseLidLease()
            }
        }
    }

    func setShowCountdownInMenuBar(_ value: Bool) {
        if UIBridge.isMirror { UIBridge.send("awake.setShowCountdownInMenuBar", ["value": value]); return }
        guard value != showCountdownInMenuBar else { return }
        showCountdownInMenuBar = value
        defaults.set(value, forKey: Keys.showCountdownInMenuBar)
    }

    func setAutoStartOnLaunch(_ value: Bool) {
        if UIBridge.isMirror { UIBridge.send("awake.setAutoStartOnLaunch", ["value": value]); return }
        guard value != autoStartOnLaunch else { return }
        autoStartOnLaunch = value
        defaults.set(value, forKey: Keys.autoStartOnLaunch)
    }

    func setDefaultDurationID(_ id: String) {
        if UIBridge.isMirror { UIBridge.send("awake.setDefaultDurationID", ["id": id]); return }
        let resolved = DurationOption.option(for: id).id
        defaultDurationID = resolved
        defaults.set(resolved, forKey: Keys.defaultDurationID)
    }

    func setStopAtLowBattery(_ value: Bool) {
        if UIBridge.isMirror { UIBridge.send("awake.setStopAtLowBattery", ["value": value]); return }
        guard value != stopAtLowBattery else { return }
        stopAtLowBattery = value
        defaults.set(value, forKey: Keys.stopAtLowBattery)
    }

    func setLowBatteryThreshold(_ value: Int) {
        if UIBridge.isMirror { UIBridge.send("awake.setLowBatteryThreshold", ["value": value]); return }
        let clamped = min(80, max(5, value))
        lowBatteryThreshold = clamped
        defaults.set(clamped, forKey: Keys.lowBatteryThreshold)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        if UIBridge.isMirror { UIBridge.send("awake.setLaunchAtLogin", ["value": enabled]); return }
        launchAtLoginPreference = enabled
        defaults.set(enabled, forKey: Keys.launchAtLoginPreference)
        if enabled {
            loginItemMessage = LoginItemManager.enable()
        } else {
            loginItemMessage = LoginItemManager.disable()
        }
        refreshLaunchAtLoginStatus()
    }

    func applyLaunchAtLoginDefaultIfNeeded() {
        if UIBridge.isMirror { return }
        if launchAtLoginPreference && !LoginItemManager.isEnabled {
            setLaunchAtLogin(true)
        } else {
            refreshLaunchAtLoginStatus()
        }
    }

    func refreshLaunchAtLoginStatus() {
        if UIBridge.isMirror { return }
        launchAtLogin = LoginItemManager.isEnabled
        if launchAtLogin {
            loginItemMessage = nil
        }
    }

    func openLoginItemsSettings() {
        if UIBridge.isMirror { UIBridge.send("awake.openLoginItemsSettings"); return }
        SMAppService.openSystemSettingsLoginItems()
    }

    func refreshSystemState() {
        if UIBridge.isMirror { return }
        refreshLaunchAtLoginStatus()
        refreshLidHelperStatus()
        updateBattery()
    }

    // MARK: - Battery

    private func updateBattery() {
        if let reading = readBattery() {
            batteryPercent = reading.percent
            isCharging = reading.charging
            isOnBattery = reading.onBattery
        } else {
            batteryPercent = nil
            isCharging = false
            isOnBattery = false
        }
    }

    private func readBattery() -> BatteryReading? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return nil
        }

        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            let type = description["Type"] as? String ?? ""
            guard type == "InternalBattery" || type.isEmpty else { continue }

            let raw = description["Current Capacity"] as? Int ?? 0
            let maxCapacity = description["Max Capacity"] as? Int ?? 100
            let percent: Int
            if maxCapacity > 0 && raw <= maxCapacity {
                percent = Int((Double(raw) / Double(maxCapacity) * 100.0).rounded())
            } else {
                percent = raw
            }
            let state = description["Power Source State"] as? String ?? ""
            return BatteryReading(
                percent: min(100, max(0, percent)),
                charging: description["Is Charging"] as? Bool ?? false,
                onBattery: state == "Battery Power"
            )
        }
        return nil
    }
    // MARK: - UI-process mirror

    func applyMirror(_ s: UIAwakeSnapshot) {
        isActive = s.isActive
        endDate = s.endDate
        activeDurationID = s.activeDurationID
        remainingSeconds = s.remainingSeconds
        batteryPercent = s.batteryPercent
        isCharging = s.isCharging
        isOnBattery = s.isOnBattery
        allowDisplaySleep = s.allowDisplaySleep
        showCountdownInMenuBar = s.showCountdownInMenuBar
        autoStartOnLaunch = s.autoStartOnLaunch
        defaultDurationID = s.defaultDurationID
        stopAtLowBattery = s.stopAtLowBattery
        lowBatteryThreshold = s.lowBatteryThreshold
        keepAwakeWithLidClosed = s.keepAwakeWithLidClosed
        launchAtLogin = s.launchAtLogin
        loginItemMessage = s.loginItemMessage
        lidLeaseActive = s.lidLeaseActive
        lidHelperAvailable = s.lidHelperAvailable
        lidHelperInstalling = s.lidHelperInstalling
        lidHelperMessage = s.lidHelperMessage
    }
}
