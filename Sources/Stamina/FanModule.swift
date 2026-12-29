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
    private var refreshQueued = false
    private var setInFlight = false
    private var helperVersion: Int?
    private var pendingManualApply = false
    private var pendingAutoApply = false
    private var manualApplyWorkItem: DispatchWorkItem?
    private var lastManualApplyAt: Date = .distantPast
    private var lastLocalTargetEditAt: Date = .distantPast
    private static let manualApplyInterval: TimeInterval = 0.12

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
        guard helperReady else { return }
        if refreshInFlight { refreshQueued = true; return }
        guard !setInFlight else { return }
        refreshInFlight = true
        helper.readFans { [weak self] json in
            guard let self = self else { return }
            self.refreshInFlight = false
            if let json = json, let data = json.data(using: .utf8),
               let decoded = try? JSONDecoder().decode([FanInfo].self, from: data) {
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
            if self.refreshQueued {
                self.refreshQueued = false
                self.refreshFans()
            }
        }
    }

    /// Slider seek is direct: update the target immediately and apply it (throttled) to the
    /// fan helper. In Auto this enters Manual at the chosen target; no Set RPM button.
    func setTargetRPM(_ value: Int) {
        if UIBridge.isMirror {
            let clamped = clampedTarget(value)
            targetRPM = clamped
            lastLocalTargetEditAt = Date()
            UIBridge.send("fans.setTargetRPM", ["value": clamped])
            return
        }
        targetRPM = clampedTarget(value)
        defaults.set(targetRPM, forKey: Keys.targetRPM)
        queueManualApply()
    }

    private func clampedTarget(_ value: Int) -> Int {
        guard !fans.isEmpty else { return max(1, value) }
        return min(max(value, Int(minAllRPM)), Int(maxAllRPM))
    }

    /// Coalesce fast slider events: at most one helper write per 0.12 s, always the latest
    /// target; one in-flight write may be followed by another with the newest target.
    private func queueManualApply(immediate: Bool = false) {
        guard helperReady, !fans.isEmpty else { return }
        pendingManualApply = true
        pendingAutoApply = false
        guard !setInFlight else { return }
        if immediate {
            manualApplyWorkItem?.cancel()
            manualApplyWorkItem = nil
            performManualApply()
            return
        }
        if manualApplyWorkItem != nil { return }
        let wait = max(0, FanModule.manualApplyInterval - Date().timeIntervalSince(lastManualApplyAt))
        if wait <= 0 { performManualApply(); return }
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.runScheduledManualApply() }
        }
        manualApplyWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + wait, execute: item)
    }

    private func runScheduledManualApply() {
        manualApplyWorkItem = nil
        guard !setInFlight else { return }
        if pendingManualApply { performManualApply() }
    }

    private func performManualApply() {
        guard !setInFlight, helperReady, !fans.isEmpty, pendingManualApply else { return }
        pendingManualApply = false
        manualApplyWorkItem?.cancel()
        manualApplyWorkItem = nil
        let target = clampedTarget(targetRPM)
        setInFlight = true
        busy = true
        lastManualApplyAt = Date()
        helper.setFanMode(manual: true, targetRPM: target) { [weak self] ok, message in
            guard let self = self else { return }
            self.setInFlight = false
            self.busy = false
            if ok {
                self.mode = .manual
                self.errorMessage = nil
            } else {
                self.errorMessage = message.isEmpty ? "Fan target write failed." : message
            }
            self.refreshFans()
            self.continueAfterApply()
        }
    }

    private func continueAfterApply() {
        if pendingAutoApply {
            pendingAutoApply = false
            performAutoApply()
        } else if pendingManualApply {
            queueManualApply()
        }
    }

    func applyAuto() {
        if UIBridge.isMirror { UIBridge.send("fans.applyAuto"); return }
        guard helperReady else { return }
        pendingManualApply = false
        pendingAutoApply = true
        manualApplyWorkItem?.cancel()
        manualApplyWorkItem = nil
        guard !setInFlight else { return }
        performAutoApply()
    }

    private func performAutoApply() {
        guard !setInFlight else { return }
        pendingAutoApply = false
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
            self.continueAfterApply()
        }
    }

    func applyManualTarget() {
        if UIBridge.isMirror { UIBridge.send("fans.applyManualTarget"); return }
        guard helperReady, !fans.isEmpty else { return }
        pendingManualApply = true
        pendingAutoApply = false
        guard !setInFlight else { return }
        manualApplyWorkItem?.cancel()
        manualApplyWorkItem = nil
        performManualApply()
    }

    private func handleInvalidated() {
        helperReady = false
        checkInFlight = false
        refreshInFlight = false
        refreshQueued = false
        setInFlight = false
        busy = false
        pendingManualApply = false
        pendingAutoApply = false
        manualApplyWorkItem?.cancel()
        manualApplyWorkItem = nil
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
        // Keep the slider local while the user is actively seeking; snapshots arrive
        // a beat later and would otherwise pull the thumb backwards mid-drag.
        if !UIBridge.isMirror || Date().timeIntervalSince(lastLocalTargetEditAt) > 0.4 {
            targetRPM = s.targetRPM
        }
        helperReady = s.helperReady
        helperMessage = s.helperMessage
        errorMessage = s.errorMessage
        busy = s.busy
        lastUpdated = s.lastUpdated
    }
}
