import Foundation
import CoreGraphics
import Combine
import AppKit
import Darwin

/// File-backed diagnostics for the External Only experiment.
enum ExternalDisplayLog {
    static let fileURL: URL = {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/Stamina", isDirectory: true)
        return dir.appendingPathComponent("external-only.log")
    }()

    static func write(_ message: String) {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let line = "\(formatter.string(from: Date())) \(message)\n"
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: fileURL.path) {
            FileManager.default.createFile(atPath: fileURL.path, contents: nil)
        }
        if let data = line.data(using: .utf8), let handle = try? FileHandle(forWritingTo: fileURL) {
            defer { try? handle.close() }
            handle.seekToEndOfFile()
            handle.write(data)
        }
        NSLog("StaminaExternalOnly: %@", message)
    }
}

/// Private SkyLight display-enable call, as used by SoloDisplay / InternalDisplayOff.
/// The symbol is resolved at runtime and is not a compatibility guarantee.
enum ExternalDisplayAPI {
    typealias Configure = @convention(c) (OpaquePointer?, UInt32, Int32) -> Int32

    static let loaded: (name: String, function: Configure)? = {
        guard let library = dlopen(
            "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",
            RTLD_LAZY | RTLD_LOCAL
        ) else {
            return nil
        }
        for name in ["SLSConfigureDisplayEnabled", "CGSConfigureDisplayEnabled"] {
            if let symbol = dlsym(library, name) {
                return (name, unsafeBitCast(symbol, to: Configure.self))
            }
        }
        return nil
    }()

    static var symbolName: String? { loaded?.name }

    static func setEnabled(_ enabled: Bool, displayID: CGDirectDisplayID, reason: String) -> (ok: Bool, detail: String) {
        guard let loaded else {
            return (false, "configure symbol unavailable")
        }
        var transaction: CGDisplayConfigRef?
        let begin = CGBeginDisplayConfiguration(&transaction)
        guard begin == .success else {
            return (false, "begin=\(begin.rawValue)")
        }
        let configureResult = loaded.function(transaction, displayID, enabled ? 1 : 0)
        guard configureResult == CGError.success.rawValue else {
            CGCancelDisplayConfiguration(transaction)
            return (false, "\(loaded.name)(display=\(displayID), enabled=\(enabled ? 1 : 0))=\(configureResult)")
        }
        let complete = CGCompleteDisplayConfiguration(transaction, .forSession)
        guard complete == .success else {
            return (false, "\(loaded.name) ok; complete=\(complete.rawValue)")
        }
        return (true, "\(loaded.name)(display=\(displayID), enabled=\(enabled ? 1 : 0)) complete=success")
    }

    static func summary() -> String {
        if let loaded {
            return "available(\(loaded.name))"
        }
        return "unavailable (dlopen/dlsym failed)"
    }
}

/// Minimal sturdy guardian: after the app disappears, reconnect the built-in panel.
/// It is started only while the panel is actually disconnected.
enum ExternalDisplayGuardian {
    static func run(parentPID: pid_t, displayID: CGDirectDisplayID) {
        ExternalDisplayLog.write("GUARDIAN START parent=\(parentPID) display=\(displayID) api=\(ExternalDisplayAPI.summary())")
        while true {
            if kill(parentPID, 0) != 0 && errno == ESRCH {
                let result = ExternalDisplayAPI.setEnabled(true, displayID: displayID, reason: "guardian")
                ExternalDisplayLog.write("GUARDIAN parent gone; restore display=\(displayID): ok=\(result.ok) \(result.detail)")
                return
            }
            usleep(1_000_000)
        }
    }
}

struct ExternalDisplayRecord {
    let id: CGDirectDisplayID
    let isBuiltin: Bool
    let isActive: Bool
    let isOnline: Bool
    let isAsleep: Bool
    let isMirrored: Bool
    let width: Int
    let height: Int
}

@MainActor
final class ExternalDisplayMode: ObservableObject {
    static let enabledKey = "externalOnlyEnabled"
    static let builtInIDKey = "externalOnlyBuiltInDisplayID"

    private let defaults: UserDefaults
    @Published private(set) var enabled: Bool
    @Published private(set) var supported: Bool
    @Published private(set) var hasExternalDisplay = false
    @Published private(set) var builtInConnected = true
    @Published private(set) var externalDisplayCount = 0
    @Published private(set) var activeDisplayCount = 0
    @Published private(set) var lastMessage: String?

    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []
    private var builtInID: CGDirectDisplayID?
    private var checkInFlight = false
    private var lastApply = Date.distantPast
    private var missingSince: Date?
    private var lastLogSignature = ""
    private var lastLogDate = Date.distantPast
    private var guardian: Process?
    private var started = false

    var displayAPIUnavailable: Bool { !supported }
    var canToggle: Bool { supported && builtInID != nil }

    var detailText: String {
        if !supported { return "Private SkyLight display API is unavailable on this macOS." }
        if builtInID == nil { return "No built-in display was found." }
        if !enabled { return "Lid open: built-in display goes off when an external display is connected." }
        if !builtInConnected {
            return hasExternalDisplay ? "Built-in display is off · external display only." : "External display removed — restoring built-in display."
        }
        if hasExternalDisplay { return "External display connected — switching…" }
        return "Waiting for an external display."
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.enabled = defaults.object(forKey: Self.enabledKey) as? Bool ?? false
        self.supported = ExternalDisplayAPI.loaded != nil
        if let saved = defaults.object(forKey: Self.builtInIDKey) as? Int {
            self.builtInID = CGDirectDisplayID(saved)
        }
        if UIBridge.isMirror { return }

        let center = NSWorkspace.shared.notificationCenter
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.reconcile(reason: "screen-parameters") }
        })
        observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            ExternalDisplayLog.write("*** wake")
            Task { @MainActor in self?.reconcile(reason: "wake") }
        })
        observers.append(center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            ExternalDisplayLog.write("*** will sleep")
            Task { @MainActor in self?.reconcile(reason: "will-sleep") }
        })

        ExternalDisplayLog.write("=== app launch / ExternalOnly logger starting: enabled=\(enabled) supported=\(supported) api=\(ExternalDisplayAPI.summary()) savedBuiltInID=\(builtInID ?? 0)")
        reconcile(reason: "launch")
        updateTimer()
        started = true
    }

    func setEnabled(_ on: Bool) {
        if UIBridge.isMirror { UIBridge.send("external.setEnabled", ["value": on]); return }
        guard on != enabled else { return }
        enabled = on
        defaults.set(on, forKey: Self.enabledKey)
        ExternalDisplayLog.write("USER TOGGLE External Only -> \(on)")
        missingSince = nil
        reconcile(reason: "toggle")
        updateTimer()
    }

    /// Called at app termination. Always tries to bring the built-in panel back.
    func shutdown() {
        ExternalDisplayLog.write("=== app termination: restoring built-in display")
        timer?.invalidate()
        timer = nil
        if let id = builtInID, !builtInConnected {
            let result = ExternalDisplayAPI.setEnabled(true, displayID: id, reason: "shutdown")
            ExternalDisplayLog.write("SHUTDOWN restore built-in=\(id): ok=\(result.ok) \(result.detail)")
        }
        stopGuardian()
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        observers.removeAll()
    }

    private func updateTimer() {
        let shouldRun = enabled || (builtInID != nil && !builtInConnected)
        if shouldRun && timer == nil {
            // Event-driven first: screen-config and sleep/wake notifications normally tell us
            // everything. The timer is only a slow fallback while enabled or while we own a
            // disconnected built-in panel (previously 2 s, which was unnecessary).
            let t = Timer(timeInterval: 30.0, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.reconcile(reason: "timer") }
            }
            t.tolerance = 5.0
            RunLoop.main.add(t, forMode: .common)
            timer = t
        } else if !shouldRun && timer != nil {
            timer?.invalidate()
            timer = nil
        }
    }

    private func snapshot() -> [ExternalDisplayRecord] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 32)
        var count: UInt32 = 0
        ids.withUnsafeMutableBufferPointer { buffer in
            _ = CGGetOnlineDisplayList(UInt32(buffer.count), buffer.baseAddress, &count)
        }
        let result = Array(ids.prefix(Int(count))).map { id -> ExternalDisplayRecord in
            let bounds = CGDisplayBounds(id)
            return ExternalDisplayRecord(
                id: id,
                isBuiltin: CGDisplayIsBuiltin(id) != 0,
                isActive: CGDisplayIsActive(id) != 0,
                isOnline: CGDisplayIsOnline(id) != 0,
                isAsleep: CGDisplayIsAsleep(id) != 0,
                isMirrored: CGDisplayIsInMirrorSet(id) != 0,
                width: Int(bounds.width),
                height: Int(bounds.height)
            )
        }
        return result
    }

    private func describe(_ displays: [ExternalDisplayRecord]) -> String {
        if displays.isEmpty { return "none" }
        return displays.map { d in
            "id=\(d.id) builtin=\(d.isBuiltin ? 1 : 0) active=\(d.isActive ? 1 : 0) online=\(d.isOnline ? 1 : 0) asleep=\(d.isAsleep ? 1 : 0) mirror=\(d.isMirrored ? 1 : 0) size=\(d.width)x\(d.height)"
        }.joined(separator: " | ")
    }

    private func logSnapshot(reason: String, displays: [ExternalDisplayRecord]) {
        let signature = "\(enabled)|\(supported)|\(builtInID ?? 0)|\(builtInConnected)|\(describe(displays))"
        let now = Date()
        if signature == lastLogSignature && reason == "timer" && now.timeIntervalSince(lastLogDate) < 10 { return }
        let msg = "state reason=\(reason) enabled=\(enabled ? 1 : 0) supported=\(supported ? 1 : 0) builtInID=\(builtInID ?? 0) builtInConnected=\(builtInConnected ? 1 : 0) externalCount=\(externalDisplayCount) displays=[\(describe(displays))]"
        ExternalDisplayLog.write(msg)
        lastLogSignature = signature
        lastLogDate = now
    }

    private func reconcile(reason: String) {
        guard !checkInFlight else { return }
        checkInFlight = true
        defer { checkInFlight = false }

        let displays = snapshot()
        let previousBuiltIn = builtInID
        if let found = displays.first(where: { $0.isBuiltin }) {
            builtInID = found.id
            defaults.set(Int(found.id), forKey: Self.builtInIDKey)
        } else if builtInID == nil, let saved = defaults.object(forKey: Self.builtInIDKey) as? Int {
            builtInID = CGDirectDisplayID(saved)
        }

        let builtIn = builtInID.flatMap { id in displays.first(where: { $0.id == id }) }
        if builtIn == nil && builtInID != nil {
            // Online list may drop the panel after soft disconnect; consult the live state directly.
            builtInConnected = CGDisplayIsActive(builtInID!) != 0 && CGDisplayIsOnline(builtInID!) != 0
        } else {
            builtInConnected = builtIn?.isActive == true && builtIn?.isOnline == true
        }
        let candidates = displays.filter { !$0.isBuiltin && $0.isOnline }
        externalDisplayCount = candidates.count
        hasExternalDisplay = externalDisplayCount > 0
        activeDisplayCount = displays.filter { $0.isActive }.count

        logSnapshot(reason: reason, displays: displays)

        guard supported else {
            lastMessage = "Private display API unavailable"
            updateTimer()
            return
        }
        guard let id = builtInID else {
            lastMessage = "No built-in display found"
            updateTimer()
            return
        }
        if previousBuiltIn != nil && previousBuiltIn != id {
            ExternalDisplayLog.write("built-in display ID changed \(previousBuiltIn ?? 0) -> \(id)")
        }

        let wantOff = enabled && hasExternalDisplay
        if wantOff {
            missingSince = nil
            if builtInConnected {
                apply(false, id: id, reason: reason)
            } else if guardian == nil || guardian?.isRunning != true {
                startGuardian()
            }
        } else if builtInConnected {
            missingSince = nil
        } else {
            // We own a disconnected built-in display but no usable external display remains.
            if enabled {
                if missingSince == nil {
                    missingSince = Date()
                    ExternalDisplayLog.write("external display missing; waiting before restore")
                    updateTimer()
                    return
                }
                if Date().timeIntervalSince(missingSince!) < 4.0 {
                    updateTimer()
                    return
                }
            }
            missingSince = nil
            apply(true, id: id, reason: reason)
        }
        updateTimer()
    }

    private func apply(_ displayEnabled: Bool, id: CGDirectDisplayID, reason: String) {
        lastApply = Date()
        let result = ExternalDisplayAPI.setEnabled(displayEnabled, displayID: id, reason: reason)
        if result.ok {
            ExternalDisplayLog.write("API OK reason=\(reason) builtIn=\(id) -> \(displayEnabled ? "enabled" : "disabled") : \(result.detail)")
            if displayEnabled {
                stopGuardian()
            } else {
                startGuardian()
            }
        } else {
            lastMessage = result.detail
            ExternalDisplayLog.write("API FAIL reason=\(reason) builtIn=\(id) -> \(displayEnabled ? "enabled" : "disabled") : \(result.detail)")
        }
    }

    private func startGuardian() {
        if let guardian, guardian.isRunning { return }
        guard let id = builtInID else { return }
        let executable = Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0])
        let process = Process()
        process.executableURL = executable
        process.arguments = ["--external-guardian", "\(ProcessInfo.processInfo.processIdentifier)", "\(id)"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            guardian = process
            ExternalDisplayLog.write("GUARDIAN launched pid=\(process.processIdentifier) for builtIn=\(id)")
        } catch {
            ExternalDisplayLog.write("GUARDIAN launch failed: \(error.localizedDescription)")
        }
    }

    private func stopGuardian() {
        if let guardian, guardian.isRunning {
            ExternalDisplayLog.write("GUARDIAN terminate pid=\(guardian.processIdentifier)")
            guardian.terminate()
        }
        guardian = nil
    }
    // MARK: - UI-process mirror

    func applyMirror(_ s: UIExternalSnapshot) {
        enabled = s.enabled
        supported = s.supported
        hasExternalDisplay = s.hasExternalDisplay
        builtInConnected = s.builtInConnected
        externalDisplayCount = s.externalDisplayCount
        activeDisplayCount = s.activeDisplayCount
        lastMessage = s.lastMessage
    }
}
