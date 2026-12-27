import Foundation

enum DecafConstants {
    static let bundleIdentifier = "com.greatyingzi.decaf"
}

enum DecafHelperConstants {
    static let machService = "com.greatyingzi.decaf.helper"
    static let pendingPath = "/Library/Application Support/Decaf/lid-awake.pending"
}

@objc protocol DecafLidHelperProtocol {
    func acquireLease(withReply reply: @escaping (Bool) -> Void)
    func releaseLease(withReply reply: @escaping (Bool) -> Void)
    func ping(withReply reply: @escaping (Bool) -> Void)
}

final class LidSleepPolicy {
    let pendingURL: URL
    private let runPmset: (Bool) -> Bool

    init(
        pendingURL: URL = URL(fileURLWithPath: ProcessInfo.processInfo.environment["DECAF_HELPER_PENDING_PATH"] ?? DecafHelperConstants.pendingPath),
        runPmset: ((Bool) -> Bool)? = nil
    ) {
        self.pendingURL = pendingURL
        self.runPmset = runPmset ?? LidSleepPolicy.runPmsetProcess
    }

    static func runPmsetProcess(_ disabled: Bool) -> Bool {
        if let mockPath = ProcessInfo.processInfo.environment["DECAF_HELPER_PMSET_MOCK"] {
            let line = disabled ? "1\n" : "0\n"
            let url = URL(fileURLWithPath: mockPath)
            if FileManager.default.fileExists(atPath: url.path) {
                if let handle = try? FileHandle(forWritingTo: url) {
                    handle.seekToEndOfFile()
                    handle.write(Data(line.utf8))
                    try? handle.close()
                }
            } else {
                try? Data(line.utf8).write(to: url)
            }
            return true
        }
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

    func enable() -> Bool {
        guard writePending() else { return false }
        if runPmset(true) {
            return true
        }
        _ = removePending()
        return false
    }

    func disable() -> Bool {
        let ok = runPmset(false)
        if ok {
            _ = removePending()
        }
        return ok
    }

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
