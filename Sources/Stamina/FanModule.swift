import Foundation
import AppKit
import Combine

struct FanInfo: Codable, Identifiable, Equatable {
    let index: Int
    let current: Double
    let min: Double
    let max: Double
    let target: Double
    let forced: Bool

    var id: Int { index }
}

/// Fans module (core of macfan): live RPM/mode, Auto, manual target RPM.
/// Writes are clamped per fan and verified in the root helper.
@MainActor
final class FanModule: ObservableObject {
    enum Mode {
        case auto
        case manual
    }

    private enum Keys {
        static let targetRPM = "fans.targetRPM"
    }

    private let defaults: UserDefaults
    private let helper: HelperClient
    private var timer: Timer?
    private var activeUISources: Set<String> = []
    private var checkInFlight = false
    private var refreshInFlight = false
    private var setInFlight = false
    private var helperVersion: Int?

    @Published private(set) var fans: [FanInfo] = []
    @Published private(set) var mode: Mode = .auto
    @Published private(set) var targetRPM: Int
    @Published private(set) var helperReady = false
    @Published private(set) var helperMessage: String?
    @Published private(set) var errorMessage: String?
    @Published private(set) var busy = false
    @Published private(set) var lastUpdated: Date?

    init(defaults: UserDefaults = .standard, helper: HelperClient) {
        self.defaults = defaults
        self.helper = helper
        let stored = defaults.object(forKey: Keys.targetRPM) as? Int ?? 3000
        self.targetRPM = max(1, stored)

        if !UIBridge.isMirror {
            helper.addInvalidationHandler { [weak self] in
                Task { @MainActor in self?.handleInvalidated() }
            }
            // One-shot read at launch; the timer runs only while a Fans UI is open.
            refreshNow()
        }
    }

    /// Sources are "popover" and "settings"; polling runs only while at least one is open.
    func setUIActive(_ source: String, _ active: Bool) {
        if UIBridge.isMirror { return }
        let wasEmpty = activeUISources.isEmpty
        if active { activeUISources.insert(source) } else { activeUISources.remove(source) }
        if activeUISources.isEmpty {
            timer?.invalidate()
            timer = nil
        } else if wasEmpty {
            startTimer()
            refreshNow()
        }
    }

    private func startTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshNow() }
        }
        t.tolerance = 0.5
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func refreshNow() {
        if UIBridge.isMirror { return }
        guard !setInFlight else { return }
        if !helperReady {
            guard !checkInFlight else { return }
            checkInFlight = true
            helper.version { [weak self] version in
                guard let self = self else { return }
                self.checkInFlight = false
                self.helperVersion = version
                self.helperReady = (version ?? 0) >= StaminaHelperConstants.helperVersion
                if !self.helperReady {
                    self.helperMessage = version == nil ? "Helper not running or too old — install/update the helper." : "Helper v\(version ?? 0) is too old — reinstall the helper."
                    return
                }
                self.helperMessage = nil
                self.refreshFans()
            }
        } else {
            refreshFans()
        }
    }

    private func refreshFans() {
        guard helperReady, !refreshInFlight, !setInFlight else { return }
        refreshInFlight = true
        helper.readFans { [weak self] json in
            guard let self = self else { return }
            self.refreshInFlight = false
            guard let json = json, let data = json.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode([FanInfo].self, from: data) else {
                return
            }
            self.fans = decoded
            self.lastUpdated = Date()
            // FnMd readback can stay 0 on some Apple Silicon firmware even after a
            // successful manual target write; keep our last verified command state.
            if !self.busy && self.mode == .manual && !decoded.isEmpty && !decoded.contains(where: { $0.forced || $0.target > 1 }) {
                self.mode = .auto
            }
            if Double(self.targetRPM) < self.minAllRPM { self.targetRPM = Int(self.minAllRPM) }
            if Double(self.targetRPM) > self.maxAllRPM { self.targetRPM = Int(self.maxAllRPM) }
        }
    }

    func setTargetRPM(_ value: Int) {
        if UIBridge.isMirror { UIBridge.send("fans.setTargetRPM", ["value": value]); return }
        let clamped = Int(min(max(Double(value), minAllRPM), maxAllRPM))
        targetRPM = clamped
        defaults.set(clamped, forKey: Keys.targetRPM)
    }

    func applyAuto() {
        if UIBridge.isMirror { UIBridge.send("fans.applyAuto"); return }
        guard helperReady, !setInFlight else { return }
        setInFlight = true
        busy = true
        helper.setFanMode(manual: false, targetRPM: 0) { [weak self] ok, message in
            guard let self = self else { return }
            self.setInFlight = false
            self.busy = false
            if ok {
                self.mode = .auto
                self.errorMessage = nil
            } else {
                self.errorMessage = message.isEmpty ? "Fan auto write failed." : message
            }
            self.refreshFans()
        }
    }

    func applyManualTarget() {
        if UIBridge.isMirror { UIBridge.send("fans.applyManualTarget"); return }
        guard helperReady, !setInFlight else { return }
        let target = Int(min(max(Double(targetRPM), minAllRPM), maxAllRPM))
        setInFlight = true
        busy = true
        helper.setFanMode(manual: true, targetRPM: target) { [weak self] ok, message in
            guard let self = self else { return }
            self.setInFlight = false
            self.busy = false
            if ok {
                self.mode = .manual
                self.targetRPM = target
                self.errorMessage = nil
            } else {
                self.errorMessage = message.isEmpty ? "Fan target write failed." : message
            }
            self.refreshFans()
        }
    }

    private func handleInvalidated() {
        helperReady = false
        checkInFlight = false
        refreshInFlight = false
        setInFlight = false
        busy = false
        helperMessage = "Helper connection lost — retrying."
        fans = []
        mode = .auto
        errorMessage = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.refreshNow()
        }
    }

    var minAllRPM: Double {
        fans.map { $0.min }.min() ?? 0
    }

    var maxAllRPM: Double {
        fans.map { $0.max }.max() ?? 0
    }

    var rangeText: String {
        guard !fans.isEmpty else { return "" }
        return "\(Int(minAllRPM))–\(Int(maxAllRPM)) rpm"
    }

    var statusText: String {
        if !helperReady { return helperMessage ?? "Helper update not available" }
        if fans.isEmpty { return "Reading fans…" }
        return fans.map { "Fan \($0.index + 1): \(Int($0.current)) rpm · \(($0.forced || mode == .manual) ? "Manual" : "Auto")" }.joined(separator: "  ·  ")
    }
    // MARK: - UI-process mirror

    func applyMirror(_ s: UIFanSnapshot) {
        fans = s.fans
        mode = s.modeManual ? .manual : .auto
        targetRPM = s.targetRPM
        helperReady = s.helperReady
        helperMessage = s.helperMessage
        errorMessage = s.errorMessage
        busy = s.busy
        lastUpdated = s.lastUpdated
    }
}
