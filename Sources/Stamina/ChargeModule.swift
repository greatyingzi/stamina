import Foundation
import AppKit
import Combine

/// Charging module: keeps the battery in a chosen band while on AC.
/// Core only: limit on/off + stop/resume thresholds + status. SMC writes happen in the root helper.
@MainActor
final class ChargeModule: ObservableObject {
    enum Status: Equatable {
        case off
        case starting
        case inactiveBattery
        case charging
        case holding
        case discharging
        case needsHelper
        case unsupported
        case error(String)
    }

    private enum Keys {
        static let enabled = "charging.enabled"
        static let stopPercent = "charging.stopPercent"
        static let resumePercent = "charging.resumePercent"
    }

    private let defaults: UserDefaults
    private let helper: HelperClient
    private var timer: Timer?
    private var checkInFlight = false
    private var leaseInFlight = false
    private var setInFlight = false
    private var configureInFlight = false
    private var bandConfigured = false
    private var lastOnBattery: Bool?
    private var allowed = true
    private var discharging = false
    private var dischargeInFlight = false
    private var dischargeSupported: Bool?
    private var lastChargeLogSignature = ""

    @Published private(set) var enabled: Bool
    @Published private(set) var stopPercent: Int
    @Published private(set) var resumePercent: Int
    @Published private(set) var batteryPercent: Int?
    @Published private(set) var isOnBattery = false
    @Published private(set) var isCharging = false
    @Published private(set) var status: Status = .off
    @Published private(set) var helperReady = false
    @Published private(set) var helperVersion: Int?
    @Published private(set) var helperMessage: String?
    @Published private(set) var leaseActive = false
    @Published private(set) var alDenteRunning = false
    @Published private(set) var lastTransition: String = ""

    init(defaults: UserDefaults = .standard, helper: HelperClient) {
        self.defaults = defaults
        self.helper = helper

        self.enabled = defaults.object(forKey: Keys.enabled) as? Bool ?? true
        let rawStop = defaults.object(forKey: Keys.stopPercent) as? Int ?? 85
        let stop = min(95, max(50, rawStop))
        self.stopPercent = stop
        let rawResume = defaults.object(forKey: Keys.resumePercent) as? Int ?? (stop - 5)
        self.resumePercent = min(stop - 5, max(40, rawResume))

        if !UIBridge.isMirror {
            helper.addInvalidationHandler { [weak self] in
                Task { @MainActor in self?.handleInvalidated() }
            }
            startTimer()
            refreshNow()
        }
    }

    private func startTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshNow() }
        }
        t.tolerance = 1.0
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// Called when the popover/settings opens and by the 60s low-frequency timer.
    func refreshNow() {
        if UIBridge.isMirror { return }
        updateBattery()
        updateAlDente()

        guard enabled else {
            status = .off
            return
        }
        guard !checkInFlight, !leaseInFlight else { return }

        checkInFlight = true
        helper.version { [weak self] version in
            guard let self = self else { return }
            self.checkInFlight = false
            self.helperVersion = version
            self.helperReady = (version ?? 0) >= StaminaHelperConstants.helperVersion
            if !self.helperReady {
                self.status = .needsHelper
                self.helperMessage = version == nil ? "Helper not running or too old — install/update the helper." : "Helper v\(version ?? 0) is too old — reinstall the helper."
                return
            }
            self.helperMessage = nil
            if !self.leaseActive {
                self.acquireChargeLease()
            } else {
                // Re-assert lease + band: a restarted helper has empty lease sets even if
                // the client NSXPCConnection object survives.
                self.acquireChargeLease(reassert: true)
            }
        }
    }

    private func acquireChargeLease(reassert: Bool = false) {
        guard enabled, helperReady, !leaseInFlight, (reassert || !leaseActive) else { return }
        leaseInFlight = true
        helper.acquireChargeLease { [weak self] ok in
            guard let self = self else { return }
            self.leaseInFlight = false
            self.leaseActive = ok
            if ok {
                if !reassert {
                    self.allowed = true
                    self.status = .starting
                }
                self.bandConfigured = false
                self.configureBandThenEvaluate()
            } else {
                self.status = .needsHelper
                self.helperMessage = "Could not acquire charge lease."
            }
        }
    }

    /// Firmware-managed and legacy charging modes both need the current 85/80 band.
    private func configureBandThenEvaluate() {
        guard enabled, helperReady, leaseActive, !configureInFlight else { return }
        configureInFlight = true
        let stop = stopPercent
        let resume = resumePercent
        helper.configureChargeBand(stopPercent: stop, resumePercent: resume) { [weak self] ok in
            guard let self = self else { return }
            self.configureInFlight = false
            if ok {
                self.bandConfigured = true
                self.helperMessage = nil
                self.evaluate()
            } else {
                self.bandConfigured = false
                self.helperMessage = "Charge helper did not accept the band — reinstall the helper."
                self.status = .needsHelper
            }
        }
    }

    func updateBattery() {
        if let state = BatteryReader.read() {
            batteryPercent = state.percent
            isCharging = state.charging
            isOnBattery = state.onBattery
        } else {
            batteryPercent = nil
            isCharging = false
            isOnBattery = false
        }
    }

    private func updateAlDente() {
        alDenteRunning = NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == "com.apphousekitchen.aldente-pro" }
    }

    private func evaluate() {
        guard enabled else { status = .off; logChargeStateIfChanged(); return }
        guard helperReady, leaseActive else { status = .needsHelper; logChargeStateIfChanged(); return }
        guard !setInFlight, !configureInFlight, !dischargeInFlight else { return }

        updateBattery()
        // While CH0I is on, IOPS reports Battery Power even though the adapter is attached.
        // Own the discharge window explicitly: keep discharging until the upper bound is met.
        let onBattery = isOnBattery && !discharging
        if onBattery != lastOnBattery {
            lastOnBattery = onBattery
            if !onBattery {
                // Fresh AC connection: normal charging state; the band decision below
                // immediately starts discharging if we are above the upper bound.
                allowed = true
            }
        }

        if onBattery {
            status = .inactiveBattery
            if discharging {
                requestDischarge(false) { [weak self] in
                    guard let self else { return }
                    if !self.allowed { self.allowed = true; self.requestAllowed(true) } else { self.updateStatus() }
                }
            } else if !allowed {
                allowed = true
                requestAllowed(true)
            } else {
                logChargeStateIfChanged()
            }
            return
        }

        guard let percent = batteryPercent else {
            status = .error("Battery level unavailable")
            logChargeStateIfChanged()
            return
        }

        if percent > stopPercent {
            if allowed {
                // Inhibit charging first, then begin the one-way discharge to the upper bound.
                requestAllowed(false) { [weak self] in self?.evaluate() }
            } else if !discharging {
                requestDischarge(true)
            } else {
                status = .discharging
                logChargeStateIfChanged()
            }
            return
        }

        if discharging {
            requestDischarge(false) { [weak self] in self?.evaluate() }
            return
        }

        let desired = ChargeModule.nextAllowed(currentAllowed: allowed, percent: percent, stop: stopPercent, resume: resumePercent)
        // Re-assert even when local state already matches: after a silent helper restart
        // the firmware limit may be inactive while our cached `allowed == false`.
        requestAllowed(desired)
        updateStatus()
    }

    /// Pure hysteresis decision; exposed to self-tests.
    static func nextAllowed(currentAllowed: Bool, percent: Int, stop: Int, resume: Int) -> Bool {
        if currentAllowed { return percent < stop }
        return percent <= resume
    }

    private func requestAllowed(_ value: Bool, completion: (() -> Void)? = nil) {
        setInFlight = true
        helper.setChargingAllowed(value) { [weak self] ok, message in
            guard let self = self else { return }
            self.setInFlight = false
            if ok {
                self.allowed = value
                self.helperMessage = nil
            } else {
                self.helperMessage = message.isEmpty ? "SMC charging write failed." : message
                if message.lowercased().contains("unsupported") {
                    self.status = .unsupported
                    completion?()
                    return
                }
            }
            self.updateStatus()
            completion?()
        }
    }

    /// CH0I is absent on some firmware-managed Macs. That is a capability limit, not an
    /// error: remember it, stop retrying, and let the holding status explain it in plain copy.
    static func isDischargeUnsupported(_ message: String) -> Bool {
        message.lowercased().contains("ch0i not available")
    }

    private func requestDischarge(_ value: Bool, completion: (() -> Void)? = nil) {
        if value, dischargeSupported == false {
            updateStatus()
            completion?()
            return
        }
        guard !dischargeInFlight else { return }
        dischargeInFlight = true
        helper.setChargeDischarging(value) { [weak self] ok, message in
            guard let self else { return }
            self.dischargeInFlight = false
            if ok {
                self.discharging = value
                self.helperMessage = nil
                self.dischargeSupported = true
            } else {
                self.discharging = false
                if ChargeModule.isDischargeUnsupported(message) {
                    self.dischargeSupported = false
                    self.helperMessage = nil
                } else {
                    self.helperMessage = message.isEmpty ? "SMC discharge write failed." : message
                }
            }
            self.updateStatus()
            completion?()
        }
    }

    private func logChargeStateIfChanged() {
        let sig = "\(enabled)|\(status)|\(allowed)|\(discharging)|\(batteryPercent ?? -1)|\(isOnBattery)|\(isCharging)|\(helperReady)|\(leaseActive)|\(stopPercent)|\(resumePercent)"
        guard sig != lastChargeLogSignature else { return }
        lastChargeLogSignature = sig
        ExternalDisplayLog.write("charge state enabled=\(enabled) status=\(status) allowed=\(allowed) discharging=\(discharging) battery=\(batteryPercent ?? -1) onBattery=\(isOnBattery) charging=\(isCharging) helperReady=\(helperReady) lease=\(leaseActive) stop=\(stopPercent) resume=\(resumePercent)")
    }

    private func updateStatus() {
        if !enabled { status = .off; logChargeStateIfChanged(); return }
        if !helperReady || !leaseActive { status = .needsHelper; logChargeStateIfChanged(); return }
        if isOnBattery && !discharging { status = .inactiveBattery; logChargeStateIfChanged(); return }
        status = discharging ? .discharging : (allowed ? .charging : .holding)
        logChargeStateIfChanged()
    }

    private func handleInvalidated() {
        helperReady = false
        leaseActive = false
        bandConfigured = false
        // XPC callbacks in flight at invalidation may never fire; clear gates so timers can retry.
        checkInFlight = false
        leaseInFlight = false
        setInFlight = false
        configureInFlight = false
        dischargeInFlight = false
        discharging = false
        dischargeSupported = nil
        status = .needsHelper
        helperMessage = "Helper connection lost — retrying."
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.refreshNow()
        }
    }

    // MARK: - Settings

    func setEnabled(_ value: Bool) {
        if UIBridge.isMirror { UIBridge.send("charge.setEnabled", ["value": value]); return }
        guard value != enabled else { return }
        ExternalDisplayLog.write("charge toggle -> \(value)")
        enabled = value
        defaults.set(value, forKey: Keys.enabled)
        if value {
            refreshNow()
        } else {
            status = .off
            if leaseActive {
                leaseActive = false
                helper.releaseChargeLease { _ in }
            }
            allowed = true
            discharging = false
            dischargeInFlight = false
            dischargeSupported = nil
            bandConfigured = false
            helperMessage = nil
        }
    }

    func setStopPercent(_ value: Int) {
        if UIBridge.isMirror { UIBridge.send("charge.setStopPercent", ["value": value]); return }
        let clamped = min(95, max(50, value))
        ExternalDisplayLog.write("charge stop -> \(clamped) (was \(stopPercent))")
        stopPercent = clamped
        defaults.set(clamped, forKey: Keys.stopPercent)
        if resumePercent > clamped - 5 {
            resumePercent = clamped - 5
            defaults.set(resumePercent, forKey: Keys.resumePercent)
        }
        bandConfigured = false
        if enabled && helperReady && leaseActive { configureBandThenEvaluate() } else { refreshNow() }
    }

    func setResumePercent(_ value: Int) {
        if UIBridge.isMirror { UIBridge.send("charge.setResumePercent", ["value": value]); return }
        let clamped = min(stopPercent - 5, max(40, value))
        ExternalDisplayLog.write("charge resume -> \(clamped) (was \(resumePercent))")
        resumePercent = clamped
        defaults.set(clamped, forKey: Keys.resumePercent)
        bandConfigured = false
        if enabled && helperReady && leaseActive { configureBandThenEvaluate() } else { refreshNow() }
    }

    var statusTitle: String {
        switch status {
        case .off: return "Limit off"
        case .starting: return "Starting…"
        case .inactiveBattery: return "Limit inactive on battery"
        case .charging: return "Charging to \(stopPercent)%"
        case .holding: return "Holding · limit \(stopPercent)%"
        case .discharging: return "Discharging to \(stopPercent)%"
        case .needsHelper: return "Charge limit unavailable"
        case .unsupported: return "Unsupported on this Mac"
        case .error(let message): return message
        }
    }

    var statusDetail: String {
        switch status {
        case .off: return "Charging normally."
        case .starting: return "Connecting to helper…"
        case .inactiveBattery: return "Plug in AC power to apply the charge limit."
        case .charging: return "Charges until \(stopPercent)%, then pauses."
        case .holding:
            if let battery = batteryPercent, battery > stopPercent {
                if helperMessage == nil, dischargeSupported == false {
                    return "Charging paused at \(battery)%. This Mac can't discharge above \(stopPercent)% — resumes below \(resumePercent)%."
                }
                if let message = helperMessage, !message.isEmpty { return "Charging paused. \(message)" }
                return "Charging paused. Battery is above \(stopPercent)% — discharge unavailable; resumes below \(resumePercent)%."
            }
            return "Charging paused; resumes below \(resumePercent)%."
        case .discharging:
            return "On AC — discharging to \(stopPercent)%, then holds; resumes below \(resumePercent)%."
        case .needsHelper: return helperMessage ?? "Reinstall the helper to enable the charge limit."
        case .unsupported: return "This Mac exposes no supported charging keys (bfF0/CHTE/CH0B)."
        case .error(let message): return message
        }
    }
    // MARK: - UI-process mirror

    func applyMirror(_ s: UIChargeSnapshot) {
        enabled = s.enabled
        stopPercent = s.stopPercent
        resumePercent = s.resumePercent
        batteryPercent = s.batteryPercent
        isOnBattery = s.isOnBattery
        isCharging = s.isCharging
        switch s.statusKind {
        case "starting": status = .starting
        case "inactiveBattery": status = .inactiveBattery
        case "charging": status = .charging
        case "holding": status = .holding
        case "discharging": status = .discharging
        case "needsHelper": status = .needsHelper
        case "unsupported": status = .unsupported
        case "error": status = .error(s.statusMessage ?? "")
        default: status = .off
        }
        helperReady = s.helperReady
        helperVersion = s.helperVersion
        helperMessage = s.helperMessage
        leaseActive = s.leaseActive
        alDenteRunning = s.alDenteRunning
        lastTransition = s.lastTransition
    }
}
