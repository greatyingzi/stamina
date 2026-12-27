import Foundation

/// Owns the machine-wide `pmset -a disablesleep` flag used while a lid lease is active.
/// The pending journal survives helper crashes and reboots: on the next helper start
/// the flag is restored to 0 before any app can acquire a new lease.
final class LidSleepPolicy {
    let pendingURL: URL
    private let runPmset: (Bool) -> Bool

    init(
        pendingURL: URL = URL(fileURLWithPath: StaminaHelperConstants.pendingPath),
        runPmset: ((Bool) -> Bool)? = nil
    ) {
        self.pendingURL = pendingURL
        self.runPmset = runPmset ?? LidSleepPolicy.runPmsetProcess
    }

    static func runPmsetProcess(_ disabled: Bool) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-a", "disablesleep", disabled ? "1" : "0"]
        process.environment = ["PATH": "/usr/sbin:/usr/bin:/sbin:/bin"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }

    var hasPendingRestore: Bool {
        FileManager.default.fileExists(atPath: pendingURL.path)
    }

    /// First lease acquired: remember what we did, then disable system sleep globally.
    func enable() -> Bool {
        guard writePending() else { return false }
        if runPmset(true) {
            return true
        }
        _ = removePending()
        return false
    }

    /// Last lease released: restore normal sleep.
    func disable() -> Bool {
        let ok = runPmset(false)
        if ok {
            _ = removePending()
        }
        return ok
    }

    /// Called once at helper startup. If a previous helper/app died with a lease active,
    /// real sleep is restored before doing anything else.
    func restorePendingIfNeeded() -> Bool {
        guard hasPendingRestore else { return true }
        let ok = runPmset(false)
        if ok {
            _ = removePending()
        }
        return ok
    }

    private func writePending() -> Bool {
        do {
            try FileManager.default.createDirectory(at: pendingURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try "lid-awake".write(to: pendingURL, atomically: true, encoding: .utf8)
            return true
        } catch {
            return false
        }
    }

    @discardableResult
    private func removePending() -> Bool {
        do {
            try FileManager.default.removeItem(at: pendingURL)
            return true
        } catch {
            return false
        }
    }
}
